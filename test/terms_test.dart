import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/features/account/data/profile_store.dart';
import 'package:oxro/features/help/presentation/screens/terms_screen.dart';
import 'package:oxro/features/home/presentation/screens/home_screen.dart';
import 'package:oxro/features/settings/presentation/screens/settings_screen.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(Container());
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ProfileStore.resetForTests();
  });

  testWidgets('Terms screen renders all sections + footer', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TermsScreen()));
    await _settle(tester);

    expect(find.byKey(const ValueKey('terms_scroll')), findsOneWidget);
    expect(find.text('Terms & Conditions'), findsOneWidget);
    expect(find.text('OXRO FOOD DELIVERY PLATFORM'), findsOneWidget);
    expect(find.text('1. Introduction'), findsOneWidget);
    expect(
      find.text('20. Customer Support and Grievance Redressal'),
      findsNothing,
    );

    await tester.dragUntilVisible(
      find.text('22. Entire Agreement'),
      find.byKey(const ValueKey('terms_scroll')),
      const Offset(0, -300),
    );
    await _settle(tester);
    expect(find.text('22. Entire Agreement'), findsOneWidget);
    expect(
      find.text('© OXRO Private Limited. All rights reserved.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Settings terms row opens Terms screen', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await _settle(tester);

    await tester.dragUntilVisible(
      find.byKey(const ValueKey('settings_terms')),
      find.byKey(const ValueKey('settings_scroll')),
      const Offset(0, -300),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('settings_terms')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('terms_scroll')), findsOneWidget);
    expect(find.text('Terms & Conditions'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Profile About us row opens Terms screen', (tester) async {
    await ProfileStore.instance.save(email: 'a@b.co', name: 'Abc');
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('profile_btn')));
    await _settle(tester);
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('profile_about')),
      find.byKey(const ValueKey('profile_scroll')),
      const Offset(0, -300),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('profile_about')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('terms_scroll')), findsOneWidget);
    expect(tester.takeException(), isNull);
    ProfileStore.resetForTests();
    await _dispose(tester);
  });

  testWidgets('Profile Account privacy row opens Terms screen', (tester) async {
    await ProfileStore.instance.save(email: 'a@b.co', name: 'Abc');
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('profile_btn')));
    await _settle(tester);
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('profile_privacy')),
      find.byKey(const ValueKey('profile_scroll')),
      const Offset(0, -300),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('profile_privacy')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('terms_scroll')), findsOneWidget);
    expect(tester.takeException(), isNull);
    ProfileStore.resetForTests();
    await _dispose(tester);
  });
}
