import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxro/features/account/data/profile_store.dart';
import 'package:oxro/features/auth/presentation/screens/login_screen.dart';
import 'package:oxro/features/home/presentation/screens/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpLogin(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
  await tester.pump(const Duration(milliseconds: 900));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ProfileStore.resetForTests();
  });

  testWidgets('login screen renders mascot and actions', (tester) async {
    await _pumpLogin(tester);

    expect(find.text('Login'), findsWidgets);
    expect(find.byKey(const ValueKey('login_phone')), findsOneWidget);
    expect(find.byKey(const ValueKey('login_google')), findsOneWidget);
    expect(find.byKey(const ValueKey('login_otp')), findsOneWidget);
    expect(
      find.bySemanticsLabel('Boy holding his chicken at the table.'),
      findsOneWidget,
    );
  });

  testWidgets('empty email shows validation', (tester) async {
    await _pumpLogin(tester);

    await tester.ensureVisible(find.byKey(const ValueKey('login_otp')));
    await tester.tap(find.byKey(const ValueKey('login_otp')));
    await tester.pump();

    expect(find.text('Please enter a valid email address.'), findsOneWidget);
  });

  testWidgets('short password shows validation', (tester) async {
    await _pumpLogin(tester);

    await tester.enterText(
      find.byKey(const ValueKey('login_phone')),
      'user@oxro.test',
    );
    await tester.enterText(find.byKey(const ValueKey('login_password')), '123');
    await tester.ensureVisible(find.byKey(const ValueKey('login_otp')));
    await tester.tap(find.byKey(const ValueKey('login_otp')));
    await tester.pump();

    expect(
      find.text('Please enter your password (at least 6 characters).'),
      findsOneWidget,
    );
  });

  testWidgets('google button is available', (tester) async {
    await _pumpLogin(tester);
    final button = tester.widget<IconButton>(
      find.descendant(
        of: find.byKey(const ValueKey('login_google')),
        matching: find.byType(IconButton),
      ),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('google sign-in navigates home in test mode', (tester) async {
    await _pumpLogin(tester);

    await tester.ensureVisible(find.byKey(const ValueKey('login_google')));
    await tester.tap(find.byKey(const ValueKey('login_google')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(ProfileStore.instance.isLoggedIn, isTrue);
    expect(ProfileStore.instance.email, 'test@example.com');
  });
}
