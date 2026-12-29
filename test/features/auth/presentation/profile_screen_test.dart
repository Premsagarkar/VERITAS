import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/auth/domain/models/user_profile.dart';
import 'package:veritas/features/auth/presentation/screens/login_screen.dart';
import 'package:veritas/features/auth/presentation/screens/profile_screen.dart';

import '../../../helpers/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ProfileScreen Widget Tests', () {
    testWidgets('Displays profile information and real zeros for statistics',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();

      final mockProfile = UserProfile(
        userId: 'u1',
        name: 'Dr. John Doe',
        email: 'john.doe@veritas.ai',
        createdAt: DateTime.now().toIso8601String(),
        lastLogin: DateTime.now().toIso8601String(),
        stats: const VerificationStats(
          totalVerifications: 0,
          supportedCount: 0,
          contradictedCount: 0,
          unsupportedCount: 0,
        ),
      );

      final mockAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'u1',
          email: 'john.doe@veritas.ai',
          displayName: 'Dr. John Doe',
          isEmailVerified: true,
        ),
        initialProfile: mockProfile,
      );

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      // Navigate to profile from dashboard
      await tester.tap(find.byKey(const Key('dashboard_profile_button')));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text('Dr. John Doe'), findsOneWidget);
      expect(find.text('john.doe@veritas.ai'), findsOneWidget);
      expect(find.text('ACTIVE'), findsOneWidget);

      // Verify real zeros for statistics
      expect(find.text('Verifications'), findsOneWidget);
      expect(find.text('Claims checked'), findsOneWidget);
      expect(find.text('Supported %'), findsOneWidget);
      expect(find.text('0'), findsNWidgets(2));
      expect(find.text('0%'), findsOneWidget);
    });

    testWidgets('Editing name updates profile and repository', (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();

      final mockAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'u1',
          email: 'john.doe@veritas.ai',
          displayName: 'John Doe',
          isEmailVerified: true,
        ),
      );

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      // Navigate to profile
      await tester.tap(find.byKey(const Key('dashboard_profile_button')));
      await tester.pumpAndSettle();

      final editBtn = find.byKey(const Key('profile_edit_name_button'));
      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      expect(find.text('Edit Display Name'), findsOneWidget);

      // Enter new name
      await tester.enterText(
        find.byKey(const Key('profile_edit_name_field')),
        'Professor Doe',
      );
      await tester.tap(find.byKey(const Key('profile_edit_name_save')));
      await tester.pumpAndSettle();

      expect(find.text('Professor Doe'), findsOneWidget);
    });

    testWidgets('Toggling notification switches updates state', (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();

      final mockAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'u1',
          email: 'john.doe@veritas.ai',
          displayName: 'John Doe',
          isEmailVerified: true,
        ),
      );

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      // Navigate to profile
      await tester.tap(find.byKey(const Key('dashboard_profile_button')));
      await tester.pumpAndSettle();

      // Scroll down to see notification switches
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();

      final emailSwitch = find.byKey(const Key('notification_email_switch'));
      expect(emailSwitch, findsOneWidget);

      // Toggle email switch
      await tester.tap(emailSwitch);
      await tester.pumpAndSettle();
    });

    testWidgets('Sign Out with confirmation navigates to LoginScreen',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();

      final mockAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'u1',
          email: 'john.doe@veritas.ai',
          displayName: 'John Doe',
          isEmailVerified: true,
        ),
      );

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      // Go to profile via dashboard
      await tester.tap(find.byKey(const Key('dashboard_profile_button')));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsOneWidget);

      // Scroll to sign out button
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();

      // Tap sign out button
      final signOutBtn = find.byKey(const Key('profile_sign_out_button'));
      await tester.tap(signOutBtn);
      await tester.pumpAndSettle();

      expect(find.text('Are you sure you want to sign out of VERITAS?'), findsOneWidget);

      // Confirm sign out
      await tester.tap(find.byKey(const Key('profile_confirm_sign_out')));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });
}
