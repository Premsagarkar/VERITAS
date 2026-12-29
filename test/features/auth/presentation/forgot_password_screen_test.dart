import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:veritas/features/auth/presentation/screens/login_screen.dart';
import 'package:veritas/features/auth/presentation/screens/password_reset_confirmation_screen.dart';

import '../../../helpers/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ForgotPasswordScreen Widget Tests', () {
    testWidgets('Validates email and triggers reset link navigation', (tester) async {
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

      // Navigate to forgot password
      await tester.tap(find.byKey(const Key('login_forgot_password_button')));
      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);

      // Submit empty
      await tester.tap(find.byKey(const Key('forgot_password_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Email address is required'), findsOneWidget);

      // Enter invalid email format
      await tester.enterText(
        find.byKey(const Key('forgot_password_email_field')),
        'invalid-email-format',
      );
      await tester.tap(find.byKey(const Key('forgot_password_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Please enter a valid email address'), findsOneWidget);

      // Enter valid email
      await tester.enterText(
        find.byKey(const Key('forgot_password_email_field')),
        'user@veritas.ai',
      );

      await tester.tap(find.byKey(const Key('forgot_password_submit_button')));
      await tester.pumpAndSettle();

      expect(find.byType(PasswordResetConfirmationScreen), findsOneWidget);
      expect(find.text('Check your email'), findsOneWidget);
      expect(find.textContaining('user@veritas.ai'), findsOneWidget);

      // Verify Back to Sign In button works
      await tester.tap(find.byKey(const Key('reset_confirmation_back_to_login')));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('Handles network error gracefully on forgot password', (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null)
        ..shouldThrowErrorOnReset = true
        ..errorMessage = 'A network error occurred. Please check your connection.';

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login_forgot_password_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('forgot_password_email_field')),
        'user@veritas.ai',
      );

      await tester.tap(find.byKey(const Key('forgot_password_submit_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('forgot_password_error_banner')), findsOneWidget);
      expect(
        find.text('A network error occurred. Please check your connection.'),
        findsOneWidget,
      );
    });
  });
}
