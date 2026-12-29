import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/depth_card.dart';
import 'package:veritas/shared/widgets/veritas_button.dart';

class PasswordResetConfirmationScreen extends ConsumerStatefulWidget {
  final String email;

  const PasswordResetConfirmationScreen({
    super.key,
    required this.email,
  });

  @override
  ConsumerState<PasswordResetConfirmationScreen> createState() =>
      _PasswordResetConfirmationScreenState();
}

class _PasswordResetConfirmationScreenState
    extends ConsumerState<PasswordResetConfirmationScreen> {
  int _cooldownSeconds = 60;
  Timer? _cooldownTimer;
  bool _isResending = false;

  @override
  void initState() {
    super.initState();
    _startCooldown(60);
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startCooldown([int seconds = 60]) {
    setState(() {
      _cooldownSeconds = seconds;
    });
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() {
          _cooldownSeconds = 0;
        });
      } else {
        setState(() {
          _cooldownSeconds--;
        });
      }
    });
  }

  Future<void> _resendResetEmail() async {
    if (_cooldownSeconds > 0 || _isResending) return;

    setState(() {
      _isResending = true;
    });

    try {
      final success = await ref
          .read(authNotifierProvider.notifier)
          .sendPasswordReset(widget.email);

      if (mounted) {
        if (success) {
          _startCooldown(60);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Password reset email sent to ${widget.email}'),
              backgroundColor: AppTokens.verdictGreen,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to resend reset email. Please try again.'),
              backgroundColor: AppTokens.verdictRed,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppTokens.verdictRed,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isResending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reset Link Sent'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go(RoutePaths.login),
        ),
      ),
      body: AppBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.space24,
                vertical: AppTokens.space24,
              ),
              child: DepthCard(
                padding: const EdgeInsets.all(AppTokens.space24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: AppTokens.verdictGreen.withValues(
                          alpha: isDark ? 0.2 : 0.12,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.mark_email_read_rounded,
                        size: 42,
                        color: AppTokens.verdictGreen,
                      ),
                    ),
                    const SizedBox(height: AppTokens.space16),
                    Text(
                      'Check your email',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: AppTokens.space8),
                    Text(
                      'We have sent password reset instructions to:\n${widget.email}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isDark
                            ? AppTokens.textSecondaryDark
                            : AppTokens.textSecondaryLight,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: AppTokens.space16),
                    Container(
                      padding: const EdgeInsets.all(AppTokens.space16),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppTokens.darkSurfaceElevated
                            : AppTokens.lightBg,
                        borderRadius: BorderRadius.circular(AppTokens.radius12),
                        border: Border.all(
                          color: isDark
                              ? AppTokens.borderDark
                              : AppTokens.borderLight,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 20,
                            color: AppTokens.tealAccent,
                          ),
                          const SizedBox(width: AppTokens.space8),
                          Expanded(
                            child: Text(
                              'If you don\'t see the email within a few minutes, check your spam or junk folder.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: isDark
                                    ? AppTokens.textSecondaryDark
                                    : AppTokens.textSecondaryLight,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.space24),
                    VeritasButton(
                      text: _cooldownSeconds > 0
                          ? 'Resend in ${_cooldownSeconds}s'
                          : 'Resend Reset Email',
                      leadingIcon: Icons.refresh_rounded,
                      variant: VeritasButtonVariant.secondary,
                      isLoading: _isResending,
                      onPressed: _cooldownSeconds > 0 || _isResending
                          ? null
                          : _resendResetEmail,
                    ),
                    const SizedBox(height: AppTokens.space12),
                    VeritasButton(
                      buttonKey: const Key('reset_confirmation_back_to_login'),
                      text: 'Back to Sign In',
                      leadingIcon: Icons.arrow_back_rounded,
                      variant: VeritasButtonVariant.primary,
                      onPressed: () => context.go(RoutePaths.login),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
