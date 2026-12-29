import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/features/auth/presentation/screens/register_screen.dart';
import 'package:veritas/features/dashboard/presentation/screens/dashboard_screen.dart';

import '../../../helpers/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RegisterScreen Widget Tests', () {
    testWidgets('Renders registration fields and components', (tester) async {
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

      // Go to Register
      await tester.tap(find.byKey(const Key('login_register_link')));
      await tester.pumpAndSettle();

      expect(find.byType(RegisterScreen), findsOneWidget);
      expect(find.byKey(const Key('register_name_field')), findsOneWidget);
      expect(find.byKey(const Key('register_email_field')), findsOneWidget);
      expect(find.byKey(const Key('register_password_field')), findsOneWidget);
      expect(find.byKey(const Key('register_confirm_password_field')), findsOneWidget);
      expect(find.byKey(const Key('register_submit_button')), findsOneWidget);
    });

    testWidgets('Validates name, email, strong password, and matching password',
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

      // Tap submit with empty form
      final submitBtn = find.byKey(const Key('register_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('Name is required'), findsOneWidget);
      expect(find.text('Email address is required'), findsOneWidget);
      expect(find.text('Password is required'), findsOneWidget);

      // Enter weak password
      await tester.enterText(find.byKey(const Key('register_name_field')), 'Jane Doe');
      await tester.enterText(find.byKey(const Key('register_email_field')), 'jane@veritas.ai');
      await tester.enterText(find.byKey(const Key('register_password_field')), 'weak');
      await tester.enterText(find.byKey(const Key('register_confirm_password_field')), 'weak');

      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('Password must be at least 8 characters'), findsOneWidget);

      // Enter mismatched confirm password
      await tester.enterText(find.byKey(const Key('register_password_field')), 'SecurePass123!');
      await tester.enterText(find.byKey(const Key('register_confirm_password_field')), 'DifferentPass123!');

      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('Passwords do not match'), findsOneWidget);
    });

    testWidgets(
        'Successful registration navigates directly to Dashboard without sending verification email',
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

      await tester.enterText(find.byKey(const Key('register_name_field')), 'Jane Doe');
      await tester.enterText(find.byKey(const Key('register_email_field')), 'jane@veritas.ai');
      await tester.enterText(find.byKey(const Key('register_password_field')), 'SecurePass123!');
      await tester.enterText(find.byKey(const Key('register_confirm_password_field')), 'SecurePass123!');

      final submitBtn = find.byKey(const Key('register_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(mockAuth.sendEmailVerificationCallCount, 0);
      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets(
        'Registration with pending sync shows non-blocking snackbar and still goes to Dashboard',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null)
        ..shouldFailSyncOnRegister = true;

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login_register_link')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('register_name_field')), 'Jane Doe');
      await tester.enterText(find.byKey(const Key('register_email_field')), 'jane2@veritas.ai');
      await tester.enterText(find.byKey(const Key('register_password_field')), 'SecurePass123!');
      await tester.enterText(find.byKey(const Key('register_confirm_password_field')), 'SecurePass123!');

      final submitBtn = find.byKey(const Key('register_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pump();

      expect(find.text('Account created. Syncing your profile...'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('Registration failure displays error banner', (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null)
        ..shouldThrowErrorOnSignUp = true
        ..errorMessage = 'This email address is already registered.';

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login_register_link')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('register_name_field')), 'Jane Doe');
      await tester.enterText(find.byKey(const Key('register_email_field')), 'existing@veritas.ai');
      await tester.enterText(find.byKey(const Key('register_password_field')), 'SecurePass123!');
      await tester.enterText(find.byKey(const Key('register_confirm_password_field')), 'SecurePass123!');

      final submitBtn = find.byKey(const Key('register_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('register_error_banner')), findsOneWidget);
      expect(find.text('This email address is already registered.'), findsOneWidget);
    });

    testWidgets('Registration network failure displays connection error banner', (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null)
        ..shouldThrowErrorOnSignUp = true
        ..errorMessage = 'A network error occurred. Please check your connection.';

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login_register_link')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('register_name_field')), 'Jane Doe');
      await tester.enterText(find.byKey(const Key('register_email_field')), 'jane@veritas.ai');
      await tester.enterText(find.byKey(const Key('register_password_field')), 'SecurePass123!');
      await tester.enterText(find.byKey(const Key('register_confirm_password_field')), 'SecurePass123!');

      final submitBtn = find.byKey(const Key('register_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('register_error_banner')), findsOneWidget);
      expect(
        find.text('A network error occurred. Please check your connection.'),
        findsOneWidget,
      );
    });
  });
}
