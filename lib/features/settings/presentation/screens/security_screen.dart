import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/depth_card.dart';

class SecurityScreen extends ConsumerWidget {
  const SecurityScreen({super.key});

  Future<void> _showSignOutDialog(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radius20)),
        title: const Text('Sign Out of VERITAS?'),
        content: const Text('You will need to sign in again to verify claims and view private reports.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            key: const Key('confirm_sign_out_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTokens.verdictRed,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radius12)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sign Out', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await ref.read(authNotifierProvider.notifier).signOut();
      if (context.mounted) {
        context.go(RoutePaths.login);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Security & Account'),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: AppBackground()),
          ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            children: [
              // User Account Card
              if (user != null) ...[
                DepthCard(
                  padding: const EdgeInsets.all(16),
                  borderRadius: AppTokens.radius18,
                  enableTilt: false,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppTokens.primaryGradient,
                        ),
                        child: CircleAvatar(
                          radius: 22,
                          backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
                          foregroundColor: colors.primary,
                          child: Text(
                            (user.email.isNotEmpty ? user.email[0] : 'U').toUpperCase(),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.displayName ?? 'VERITAS Member',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user.email,
                              style: TextStyle(
                                color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: user.isEmailVerified
                              ? AppTokens.verdictGreen.withValues(alpha: 0.15)
                              : Colors.amber.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          user.isEmailVerified ? 'VERIFIED' : 'UNVERIFIED',
                          style: TextStyle(
                            color: user.isEmailVerified ? AppTokens.verdictGreen : Colors.amber.shade700,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],

              // Credentials Section
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'AUTHENTICATION & CREDENTIALS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: AppTokens.textSecondaryDark,
                  ),
                ),
              ),
              DepthCard(
                padding: EdgeInsets.zero,
                borderRadius: AppTokens.radius18,
                enableTilt: false,
                child: Column(
                  children: [
                    ListTile(
                      key: const Key('settings_change_password_tile'),
                      leading: Icon(Icons.lock_reset_rounded, color: colors.primary),
                      title: const Text('Change Password', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Update your Firebase authentication credentials', style: TextStyle(fontSize: 12)),
                      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                      onTap: () => context.push(RoutePaths.changePassword),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.verified_user_outlined, color: colors.primary),
                      title: const Text('Email Verification Status', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        user?.isEmailVerified == true
                            ? 'Email is confirmed and verified'
                            : 'Pending confirmation link',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: Icon(
                        user?.isEmailVerified == true ? Icons.check_circle_rounded : Icons.pending_rounded,
                        color: user?.isEmailVerified == true ? AppTokens.verdictGreen : Colors.amber,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Session Section
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'SESSION',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: AppTokens.textSecondaryDark,
                  ),
                ),
              ),
              DepthCard(
                padding: EdgeInsets.zero,
                borderRadius: AppTokens.radius18,
                enableTilt: false,
                child: ListTile(
                  key: const Key('settings_sign_out_tile'),
                  leading: const Icon(Icons.logout_rounded, color: AppTokens.verdictRed),
                  title: const Text('Sign Out', style: TextStyle(fontWeight: FontWeight.w700, color: AppTokens.verdictRed)),
                  subtitle: const Text('Terminate current session on this device', style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppTokens.verdictRed),
                  onTap: () => _showSignOutDialog(context, ref),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
