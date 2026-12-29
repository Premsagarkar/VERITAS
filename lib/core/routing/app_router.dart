import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/features/admin/presentation/screens/admin_screen.dart';
import 'package:veritas/features/assistant/presentation/screens/assistant_screen.dart';
import 'package:veritas/features/auth/presentation/screens/change_password_screen.dart';
import 'package:veritas/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:veritas/features/auth/presentation/screens/login_screen.dart';
import 'package:veritas/features/auth/presentation/screens/password_reset_confirmation_screen.dart';
import 'package:veritas/features/auth/presentation/screens/profile_screen.dart';
import 'package:veritas/features/auth/presentation/screens/register_screen.dart';
import 'package:veritas/features/auth/presentation/screens/verify_email_screen.dart';
import 'package:veritas/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:veritas/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:veritas/features/settings/presentation/screens/settings_screen.dart';
import 'package:veritas/features/settings/presentation/screens/appearance_screen.dart';
import 'package:veritas/features/settings/presentation/screens/language_screen.dart';
import 'package:veritas/features/settings/presentation/screens/notifications_screen.dart';
import 'package:veritas/features/settings/presentation/screens/privacy_screen.dart';
import 'package:veritas/features/settings/presentation/screens/security_screen.dart';
import 'package:veritas/features/splash/presentation/screens/splash_screen.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/features/history/presentation/screens/history_screen.dart';
import 'package:veritas/features/saved/presentation/screens/saved_reports_screen.dart';
import 'package:veritas/features/verification/presentation/screens/citation_verify_screen.dart';
import 'package:veritas/features/verification/presentation/screens/claim_detail_screen.dart';
import 'package:veritas/features/verification/presentation/screens/document_upload_screen.dart';
import 'package:veritas/features/verification/presentation/screens/ocr_preview_screen.dart';
import 'package:veritas/core/motion/motion.dart';
import 'package:veritas/features/verification/presentation/screens/progress_screen.dart';
import 'package:veritas/features/verification/presentation/screens/verification_result_screen.dart';
import 'package:veritas/features/verification/presentation/screens/verify_screen.dart';

Page<dynamic> _buildPageTransition({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  return buildParallaxTransitionPage<void>(
    state: state,
    child: child,
  );
}

final routerInitialLocationProvider =
    Provider<String>((ref) => RoutePaths.splash);

final routerProvider = Provider<GoRouter>((ref) {
  final initialLocation = ref.watch(routerInitialLocationProvider);
  final navigatorKey = GlobalKey<NavigatorState>(debugLabel: 'rootNavigator');
  return GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: RoutePaths.splash,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const SplashScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.onboarding,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const OnboardingScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.login,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const LoginScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.register,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const RegisterScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.verifyEmail,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const VerifyEmailScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.forgotPassword,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const ForgotPasswordScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.passwordResetConfirmation,
        pageBuilder: (context, state) {
          final email = state.uri.queryParameters['email'] ?? '';
          return _buildPageTransition(
            context: context,
            state: state,
            child: PasswordResetConfirmationScreen(email: email),
          );
        },
      ),
      GoRoute(
        path: RoutePaths.dashboard,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const DashboardScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.profile,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const ProfileScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.changePassword,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const ChangePasswordScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.settings,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const SettingsScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.settingsAppearance,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const AppearanceScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.settingsLanguage,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const LanguageScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.settingsNotifications,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const NotificationsScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.settingsPrivacy,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const PrivacyScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.settingsSecurity,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const SecurityScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.admin,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const AdminScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.verify,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const VerifyScreen(),
        ),
      ),
      GoRoute(
        path: '${RoutePaths.progress}/:jobId',
        pageBuilder: (context, state) {
          final jobId = state.pathParameters['jobId'] ?? '';
          final initialVerificationId = state.uri.queryParameters['verificationId'];
          return _buildPageTransition(
            context: context,
            state: state,
            child: ProgressScreen(
              jobId: jobId,
              initialVerificationId: initialVerificationId,
            ),
          );
        },
      ),
      GoRoute(
        path: '${RoutePaths.verificationResult}/:id',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          final initialData = state.extra is VerificationDetail ? state.extra as VerificationDetail : null;
          return _buildPageTransition(
            context: context,
            state: state,
            child: VerificationResultScreen(
              verificationId: id,
              initialData: initialData,
            ),
          );
        },
      ),
      GoRoute(
        path: RoutePaths.claimDetail,
        pageBuilder: (context, state) {
          final claim = state.extra as ClaimModel;
          return _buildPageTransition(
            context: context,
            state: state,
            child: ClaimDetailScreen(claim: claim),
          );
        },
      ),
      GoRoute(
        path: RoutePaths.history,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const HistoryScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.savedReports,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const SavedReportsScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.documentUpload,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const DocumentUploadScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.ocrPreview,
        pageBuilder: (context, state) {
          final extra = state.extra;
          if (extra is Map<String, dynamic>) {
            return _buildPageTransition(
              context: context,
              state: state,
              child: OcrPreviewScreen(
                initialText: extra['initialText'] as String?,
                imageName: extra['imageName'] as String?,
                imageBytes: extra['imageBytes'] as Uint8List?,
              ),
            );
          }
          return _buildPageTransition(
            context: context,
            state: state,
            child: const OcrPreviewScreen(),
          );
        },
      ),
      GoRoute(
        path: RoutePaths.citationVerify,
        pageBuilder: (context, state) {
          final extra = state.extra;
          if (extra is Map<String, dynamic>) {
            return _buildPageTransition(
              context: context,
              state: state,
              child: CitationVerifyScreen(
                initialClaim: extra['claim'] as String?,
                initialCitation: extra['citation'] as String?,
              ),
            );
          }
          return _buildPageTransition(
            context: context,
            state: state,
            child: const CitationVerifyScreen(),
          );
        },
      ),
      GoRoute(
        path: RoutePaths.assistant,
        pageBuilder: (context, state) => _buildPageTransition(
          context: context,
          state: state,
          child: const AssistantScreen(),
        ),
      ),
    ],
  );
});
