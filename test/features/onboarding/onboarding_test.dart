import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/features/auth/presentation/screens/login_screen.dart';
import 'package:veritas/features/auth/presentation/screens/register_screen.dart';
import 'package:veritas/features/onboarding/presentation/screens/onboarding_screen.dart';

import '../../helpers/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Onboarding Flow Tests', () {
    testWidgets('Renders all 4 onboarding pages and advances via Continue/Get Started',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: false,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null);

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      // Page 1
      expect(find.text('Verify AI-Generated Text'), findsOneWidget);
      expect(find.text('STEP 1: CLAIM EXTRACTION'), findsOneWidget);
      expect(find.byKey(const Key('onboarding_skip_button')), findsOneWidget);

      // Tap Continue to Page 2
      await tester.tap(find.byKey(const Key('onboarding_next_button')));
      await tester.pumpAndSettle();

      expect(find.text('Multi-Source Evidence Search'), findsOneWidget);
      expect(find.text('STEP 2: EVIDENCE RETRIEVAL'), findsOneWidget);

      // Tap Continue to Page 3
      await tester.tap(find.byKey(const Key('onboarding_next_button')));
      await tester.pumpAndSettle();

      expect(find.text('Deterministic Verdicts'), findsOneWidget);
      expect(find.text('SUPPORTED'), findsOneWidget);
      expect(find.text('CONTRADICTED'), findsOneWidget);
      expect(find.text('UNSUPPORTED'), findsOneWidget);

      // Tap Continue to Page 4
      await tester.tap(find.byKey(const Key('onboarding_next_button')));
      await tester.pumpAndSettle();

      expect(find.text('Audit Trails & PDF Reports'), findsOneWidget);
      expect(find.byKey(const Key('onboarding_get_started_button')), findsOneWidget);

      // Tap Get Started
      await tester.tap(find.byKey(const Key('onboarding_get_started_button')));
      await tester.pumpAndSettle();

      // Check onboarding completed flag is persisted
      expect(prefs.getBool(AppConstants.keyOnboardingCompleted), isTrue);
      // Navigates to Register screen
      expect(find.byType(RegisterScreen), findsOneWidget);
    });

    testWidgets('Tapping Skip persists completion and navigates to LoginScreen',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: false,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null);

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingScreen), findsOneWidget);

      // Tap Skip
      await tester.tap(find.byKey(const Key('onboarding_skip_button')));
      await tester.pumpAndSettle();

      expect(prefs.getBool(AppConstants.keyOnboardingCompleted), isTrue);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('Tapping Already have an account? Sign In persists completion and navigates to LoginScreen',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: false,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(initialUser: null);

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      // Tap Sign In
      await tester.tap(find.byKey(const Key('onboarding_sign_in_button')));
      await tester.pumpAndSettle();

      expect(prefs.getBool(AppConstants.keyOnboardingCompleted), isTrue);
      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });
}
