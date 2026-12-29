import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:veritas/features/auth/presentation/screens/login_screen.dart';
import 'package:veritas/features/auth/presentation/screens/register_screen.dart';
import 'package:veritas/features/dashboard/presentation/screens/dashboard_screen.dart';

import '../../../helpers/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LoginScreen Widget Tests', () {
    testWidgets('Renders all login fields and links properly', (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null);

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byKey(const Key('login_email_field')), findsOneWidget);
      expect(find.byKey(const Key('login_password_field')), findsOneWidget);
      expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
      expect(find.byKey(const Key('login_forgot_password_button')), findsOneWidget);
      expect(find.byKey(const Key('login_register_link')), findsOneWidget);
    });

    testWidgets('Shows validation errors when submitting empty form', (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null);

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      // Tap submit without typing
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Email address is required'), findsOneWidget);
      expect(find.text('Please enter your password'), findsOneWidget);
    });

    testWidgets('Successful login navigates directly to Dashboard',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null);

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'verified@veritas.ai',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Password123!',
      );

      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('Login with unverified email navigates directly to Dashboard',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null);

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'unverified@veritas.ai',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Password123!',
      );

      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('Failed login displays error banner', (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null)
        ..shouldThrowErrorOnSignIn = true
        ..errorMessage = 'Invalid email or password.';

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'user@veritas.ai',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'WrongPassword123!',
      );

      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login_error_banner')), findsOneWidget);
      expect(find.text('Invalid email or password.'), findsOneWidget);
    });

    testWidgets('Tapping Forgot password navigates to ForgotPasswordScreen',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null);

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login_forgot_password_button')));
      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(find.text('Forgot your password?'), findsOneWidget);
    });

    testWidgets('Tapping Create Account navigates to RegisterScreen',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null);

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login_register_link')));
      await tester.pumpAndSettle();

      expect(find.byType(RegisterScreen), findsOneWidget);
      expect(find.text('Create your account'), findsOneWidget);
    });
  });
}
