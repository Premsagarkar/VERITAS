import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:veritas/features/auth/presentation/screens/login_screen.dart';
import 'package:veritas/features/auth/presentation/screens/register_screen.dart';
import 'package:veritas/features/auth/presentation/screens/verify_email_screen.dart';

import '../../../helpers/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Auth Screens Layout Responsiveness & Visibility Tests', () {
    testWidgets('LoginScreen submit button is visible and on screen at 360x640 with text scale 1.5',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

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

      final submitBtn = find.byKey(const Key('login_submit_button'));
      expect(submitBtn, findsOneWidget);

      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();

      // Verify submit button is rendered within viewport and hittable
      final submitRect = tester.getRect(submitBtn);
      expect(submitRect.top, greaterThanOrEqualTo(0.0));
      expect(submitRect.bottom, lessThanOrEqualTo(640.0));
    });

    testWidgets(
        'RegisterScreen submit button is visible and on screen after scrolling at 360x640 with text scale 1.5',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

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

      // Navigate to Register
      final registerLink = find.byKey(const Key('login_register_link'));
      await tester.ensureVisible(registerLink);
      await tester.tap(registerLink);
      await tester.pumpAndSettle();

      expect(find.byType(RegisterScreen), findsOneWidget);

      final submitBtn = find.byKey(const Key('register_submit_button'));
      expect(submitBtn, findsOneWidget);

      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();

      final submitRect = tester.getRect(submitBtn);
      expect(submitRect.top, greaterThanOrEqualTo(0.0));
      expect(submitRect.bottom, lessThanOrEqualTo(640.0));
    });

    testWidgets(
        'ForgotPasswordScreen submit button is visible and on screen after scrolling at 360x640 with text scale 1.5',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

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

      // Navigate to Forgot Password
      final forgotBtn = find.byKey(const Key('login_forgot_password_button'));
      await tester.ensureVisible(forgotBtn);
      await tester.tap(forgotBtn);
      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);

      final submitBtn = find.byKey(const Key('forgot_password_submit_button'));
      expect(submitBtn, findsOneWidget);

      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();

      final submitRect = tester.getRect(submitBtn);
      expect(submitRect.top, greaterThanOrEqualTo(0.0));
      expect(submitRect.bottom, lessThanOrEqualTo(640.0));
    });

    testWidgets(
        'VerifyEmailScreen primary button is visible and on screen after scrolling at 360x640 with text scale 1.5',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'u1',
          email: 'unverified@veritas.ai',
          isEmailVerified: false,
        ),
      );

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
        initialLocation: RoutePaths.verifyEmail,
      ));
      await tester.pumpAndSettle();

      expect(find.byType(VerifyEmailScreen), findsOneWidget);

      final primaryBtn = find.byKey(const Key('verify_email_check_button'));
      expect(primaryBtn, findsOneWidget);

      await tester.ensureVisible(primaryBtn);
      await tester.pumpAndSettle();

      final primaryRect = tester.getRect(primaryBtn);
      expect(primaryRect.top, greaterThanOrEqualTo(0.0));
      expect(primaryRect.bottom, lessThanOrEqualTo(640.0));
    });
  });
}
