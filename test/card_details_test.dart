import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oxro/features/checkout/data/card_network.dart';
import 'package:oxro/features/checkout/data/card_token_service.dart';
import 'package:oxro/features/checkout/data/payment_store.dart';
import 'package:oxro/features/checkout/data/saved_card.dart';
import 'package:oxro/features/checkout/presentation/screens/payment_method_screen.dart';
import 'package:oxro/features/wallet/data/wallet_store.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _openDebit(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(home: PaymentMethodScreen()));
  await _settle(tester);
  final addDebit = find.text('Add Debit Card');
  await tester.scrollUntilVisible(
    addDebit,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await _settle(tester);
  await tester.tap(addDebit);
  await _settle(tester);
  expect(find.text('Debit Card Details'), findsOneWidget);
}

Future<void> _enterValidCard(
  WidgetTester tester, {
  required String number,
  String name = 'Sachin V',
  String expiry = '12/30',
  String cvv = '123',
}) async {
  await tester.enterText(
    find.byKey(const ValueKey('card_number_field')),
    number,
  );
  await tester.pump();
  await tester.enterText(find.byKey(const ValueKey('card_name_field')), name);
  await tester.pump();
  await tester.enterText(
    find.byKey(const ValueKey('card_expiry_field')),
    expiry,
  );
  await tester.pump();
  await tester.enterText(find.byKey(const ValueKey('card_cvv_field')), cvv);
  await tester.pump();
}

void main() {
  setUp(() {
    PaymentStore.resetForTests();
    CardTokenService.resetForTests();
    WalletStore.resetForTests();
  });

  test('Card network detection', () {
    expect(CardNetworkDetector.detect('4111'), CardNetwork.visa);
    expect(CardNetworkDetector.detect('5555'), CardNetwork.mastercard);
    expect(CardNetworkDetector.detect('2221'), CardNetwork.mastercard);
    expect(CardNetworkDetector.detect('6076'), CardNetwork.rupay);
    expect(CardNetworkDetector.detect('4'), CardNetwork.unknown);
    expect(CardNetworkDetector.detect(''), CardNetwork.unknown);
  });

  test('Luhn validation', () {
    expect(CardNetworkDetector.luhnValid('4111111111111111'), isTrue);
    expect(CardNetworkDetector.luhnValid('5555555555554444'), isTrue);
    expect(CardNetworkDetector.luhnValid('4111111111111112'), isFalse);
  });

  test(
    'Card save errors distinguish backend, auth, validation and gateway',
    () {
      expect(
        CardTokenService.errorMessageFor(
          _FakeResponse(400, '{"error":"Card number is invalid"}'),
        ),
        'Card number is invalid',
      );
      expect(
        CardTokenService.errorMessageFor(
          _FakeResponse(401, '{"error":"Unauthorized"}'),
        ),
        contains('Authentication failed'),
      );
      expect(
        CardTokenService.errorMessageFor(
          _FakeResponse(404, '{"error":"Not found"}'),
        ),
        contains('backend needs an update'),
      );
      expect(
        CardTokenService.errorMessageFor(
          _FakeResponse(
            503,
            '{"error":"Card saving is not configured on the server"}',
          ),
        ),
        contains('not configured'),
      );
      expect(
        CardTokenService.errorMessageFor(
          _FakeResponse(502, '{"error":"Bad gateway"}'),
        ),
        contains('payment gateway'),
      );
      expect(
        CardTokenService.errorMessageFor(
          _FakeResponse(500, '{"error":"boom"}'),
        ),
        'boom',
      );
      expect(
        CardTokenService.errorMessageForException(SocketException('offline')),
        contains('Backend unavailable'),
      );
    },
  );

  testWidgets('Case 1: Visa detected and saves masked card', (tester) async {
    await _openDebit(tester);
    await _enterValidCard(tester, number: '4111111111111111');
    expect(find.byKey(const ValueKey('card_network_badge')), findsOneWidget);
    expect(find.text('Visa'), findsWidgets);
    final btn = tester.widget<FilledButton>(
      find.byKey(const ValueKey('card_save_button')),
    );
    expect(btn.onPressed, isNotNull);
    await tester.tap(find.byKey(const ValueKey('card_save_button')));
    await _settle(tester);

    expect(find.text('Debit Card Details'), findsNothing);
    expect(find.textContaining('•••• 1111'), findsWidgets);
    expect(PaymentStore.instance.paymentLabel, contains('•••• 1111'));
    expect(PaymentStore.instance.paymentLabel, contains('Visa'));
  });

  testWidgets('Case 2: Mastercard detected', (tester) async {
    await _openDebit(tester);
    await _enterValidCard(tester, number: '5555555555554444');
    expect(find.text('Mastercard'), findsWidgets);
    expect(find.byKey(const ValueKey('card_network_badge')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('card_save_button')));
    await _settle(tester);
    expect(find.textContaining('•••• 4444'), findsWidgets);
    expect(PaymentStore.instance.paymentLabel, contains('Mastercard'));
  });

  testWidgets('Case 3: RuPay detected', (tester) async {
    await _openDebit(tester);
    await _enterValidCard(tester, number: '6521517302913991');
    expect(find.text('RuPay'), findsWidgets);
    expect(find.byKey(const ValueKey('card_network_badge')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('card_save_button')));
    await _settle(tester);
    expect(PaymentStore.instance.paymentLabel, contains('RuPay'));
    expect(PaymentStore.instance.paymentLabel, contains('•••• 3991'));
  });

  testWidgets('Case 4: incomplete number shows no incorrect network', (
    tester,
  ) async {
    await _openDebit(tester);
    await tester.enterText(
      find.byKey(const ValueKey('card_number_field')),
      '41',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('card_network_badge')), findsNothing);
    final btn = tester.widget<FilledButton>(
      find.byKey(const ValueKey('card_save_button')),
    );
    expect(btn.onPressed, isNull);
  });

  testWidgets('Case 5: invalid card number shows validation', (tester) async {
    await _openDebit(tester);
    await _enterValidCard(tester, number: '4111111111111112');
    await tester.tap(find.byKey(const ValueKey('card_save_button')));
    await _settle(tester);
    expect(find.text('Card number is invalid'), findsOneWidget);
    expect(find.text('Debit Card Details'), findsOneWidget);
  });

  testWidgets('Case 6: expired card shows validation', (tester) async {
    await _openDebit(tester);
    await _enterValidCard(tester, number: '4111111111111111', expiry: '01/20');
    await tester.tap(find.byKey(const ValueKey('card_save_button')));
    await _settle(tester);
    expect(find.text('Card has expired'), findsOneWidget);
    final btn = tester.widget<FilledButton>(
      find.byKey(const ValueKey('card_save_button')),
    );
    expect(btn.onPressed, isNull);
  });

  testWidgets('Case 7: invalid/empty CVV shows validation', (tester) async {
    await _openDebit(tester);
    await _enterValidCard(tester, number: '4111111111111111', cvv: '12');
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('card_save_button')))
          .onPressed,
      isNull,
    );
    expect(find.text('Enter a valid CVV'), findsOneWidget);
  });

  testWidgets('Case 8: valid card saves and returns to payment screen', (
    tester,
  ) async {
    CardTokenService.debugTokenize =
        ({
          required String number,
          required String expiryMonth,
          required String expiryYear,
          required String cvv,
          required String holderName,
          required String cardType,
        }) async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          final digits = CardNetworkDetector.digitsOnly(number);
          return SavedCard(
            id: 'test_card_1',
            network: CardNetworkDetector.detect(digits),
            last4: digits.substring(digits.length - 4),
            cardType: cardType,
            tokenId: 'tok_test_1',
          );
        };
    await _openDebit(tester);
    await _enterValidCard(tester, number: '4111111111111111');
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('card_save_button')))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const ValueKey('card_save_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await _settle(tester);
    await tester.pump(const Duration(milliseconds: 250));
    await _settle(tester);
    expect(find.text('Debit Card Details'), findsNothing);
    expect(find.text('Add Debit Card'), findsOneWidget);
  });

  testWidgets('Case 9: saved card appears, masked, selectable', (tester) async {
    await _openDebit(tester);
    await _enterValidCard(tester, number: '4111111111111111');
    await tester.tap(find.byKey(const ValueKey('card_save_button')));
    await _settle(tester);

    final cardFinder = find.textContaining('•••• 1111');
    expect(cardFinder, findsWidgets);
    expect(find.textContaining('4111 1111'), findsNothing);

    await tester.tap(cardFinder.first);
    await _settle(tester);
    expect(PaymentStore.instance.method.name, 'card');
    expect(PaymentStore.instance.paymentLabel, contains('•••• 1111'));
  });

  testWidgets('Case 10: backend failure shows real error, no fake saved card', (
    tester,
  ) async {
    CardTokenService.debugTokenize =
        ({
          required String number,
          required String expiryMonth,
          required String expiryYear,
          required String cvv,
          required String holderName,
          required String cardType,
        }) async {
          throw Exception(
            CardTokenService.errorMessageFor(
              _FakeResponse(404, '{"error":"Not found"}'),
            ),
          );
        };
    addTearDown(CardTokenService.resetForTests);
    await _openDebit(tester);
    await _enterValidCard(tester, number: '5555555555554444');
    await tester.tap(find.byKey(const ValueKey('card_save_button')));
    await _settle(tester);

    expect(find.text('Debit Card Details'), findsOneWidget);
    expect(find.textContaining('backend needs an update'), findsOneWidget);
    expect(PaymentStore.instance.savedCards, isEmpty);
    expect(PaymentStore.instance.selectedCard, isNull);
  });
}

class _FakeResponse {
  _FakeResponse(this.statusCode, this.body);
  final int statusCode;
  final String body;
}
