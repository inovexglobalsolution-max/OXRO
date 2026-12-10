import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxro/features/account/data/profile_store.dart';
import 'package:oxro/features/auth/presentation/screens/sign_up_screen.dart';
import 'package:oxro/features/home/presentation/screens/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpSignUp(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(home: SignUpScreen()));
  await tester.pump(const Duration(milliseconds: 900));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ProfileStore.resetForTests();
  });

  testWidgets('sign up screen shows google option', (tester) async {
    await _pumpSignUp(tester);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('signup_google')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('signup_google')), findsOneWidget);
  });

  testWidgets('google sign-in from sign up navigates home in test mode', (
    tester,
  ) async {
    await _pumpSignUp(tester);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('signup_google')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('signup_google')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(ProfileStore.instance.isLoggedIn, isTrue);
    expect(ProfileStore.instance.email, 'test@example.com');
  });
}
