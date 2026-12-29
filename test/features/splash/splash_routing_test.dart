import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:veritas/features/auth/presentation/screens/login_screen.dart';
import 'package:veritas/features/onboarding/presentation/screens/onboarding_screen.dart';

import '../../helpers/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Splash Routing Decision Tests', () {
    testWidgets('Routes to Dashboard when user is authenticated and email is verified',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();

      final mockAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'u1',
          email: 'verified@veritas.ai',
          isEmailVerified: true,
        ),
      );

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('Routes to Dashboard when user is authenticated even if email is unverified',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      final prefs = await SharedPreferences.getInstance();

      final mockAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'u2',
          email: 'unverified@veritas.ai',
          isEmailVerified: false,
        ),
      );

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
      ));
      await tester.pumpAndSettle();

      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('Routes to OnboardingScreen when user is unauthenticated and onboarding is NOT completed',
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
      expect(find.text('Verify AI-Generated Text'), findsOneWidget);
    });

    testWidgets('Routes to LoginScreen when user is unauthenticated and onboarding IS completed',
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

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Welcome back'), findsOneWidget);
    });
  });
}
