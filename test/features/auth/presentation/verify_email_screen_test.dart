import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/auth/presentation/screens/login_screen.dart';
import 'package:veritas/features/auth/presentation/screens/verify_email_screen.dart';
import 'package:veritas/features/dashboard/presentation/screens/dashboard_screen.dart';

import '../../../helpers/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VerifyEmailScreen Widget Tests', () {
    testWidgets('Renders unverified email UI with refresh and resend buttons',
        (tester) async {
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
      expect(find.text('Verify your email address'), findsOneWidget);
      expect(find.textContaining('unverified@veritas.ai'), findsOneWidget);
      expect(find.byKey(const Key('verify_email_check_button')), findsOneWidget);
      expect(find.byKey(const Key('verify_email_resend_button')), findsOneWidget);
    });

    testWidgets('Tapping Resend button starts cooldown timer', (tester) async {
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

      // Tap Resend
      await tester.tap(find.byKey(const Key('verify_email_resend_button')));
      await tester.pump();

      expect(find.textContaining('Resend available in'), findsOneWidget);

      // Advance clock by 60s
      await tester.pump(const Duration(seconds: 61));
      expect(find.text('Resend Verification Email'), findsOneWidget);
    });

    testWidgets('Tapping Refresh navigates to Dashboard if verified', (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'u1',
          email: 'user@veritas.ai',
          isEmailVerified: false,
        ),
      );

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
        initialLocation: RoutePaths.verifyEmail,
      ));
      await tester.pumpAndSettle();

      // Mark user verified on backend
      mockAuth.setCurrentUser(const AuthUser(
        id: 'u1',
        email: 'user@veritas.ai',
        isEmailVerified: true,
      ));

      // Tap Refresh
      await tester.tap(find.byKey(const Key('verify_email_check_button')));
      await tester.pumpAndSettle();

      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('Sign Out button navigates to LoginScreen', (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'u1',
          email: 'user@veritas.ai',
          isEmailVerified: false,
        ),
      );

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
        initialLocation: RoutePaths.verifyEmail,
      ));
      await tester.pumpAndSettle();

      final signOutButton = find.byKey(const Key('verify_email_signout_button'));
      await tester.ensureVisible(signOutButton);
      await tester.tap(signOutButton);
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });
}
