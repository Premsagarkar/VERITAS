import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/theme_extensions.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/features/auth/utils/auth_validators.dart';
import 'package:veritas/shared/widgets/icon_tile.dart';
import 'package:veritas/shared/widgets/info_note.dart';
import 'package:veritas/shared/widgets/pressable_card.dart';
import 'package:veritas/shared/widgets/veritas_button.dart';
import 'package:veritas/shared/widgets/veritas_text_field.dart';

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  bool _isChecking = false;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;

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

  Future<void> _checkVerification() async {
    setState(() {
      _isChecking = true;
    });

    final isVerified = await ref
        .read(authNotifierProvider.notifier)
        .checkEmailVerification();

    if (!mounted) return;

    setState(() {
      _isChecking = false;
    });

    if (isVerified) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Email verified successfully! Welcome to VERITAS.'),
          backgroundColor: Color(0xFF2E9D5B),
        ),
      );
      context.go(RoutePaths.dashboard);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Email not verified yet. Please click the link in your email and tap below.',
          ),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _resendEmail() async {
    if (_cooldownSeconds > 0) return;

    final success = await ref
        .read(authNotifierProvider.notifier)
        .sendEmailVerification();
    if (!mounted) return;

    if (success) {
      _startCooldown(60);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Verification link has been sent to your email.'),
          backgroundColor: Color(0xFF5B3FA6),
        ),
      );
    } else {
      final error = ref.read(authNotifierProvider).errorMessage ??
          'Failed to send verification email';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
  }

  Future<void> _showChangeEmailDialog() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => const _ChangeEmailDialog(),
    );

    if (changed == true && mounted) {
      _startCooldown(60);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Email updated. Please check your new inbox for verification.',
          ),
          backgroundColor: Color(0xFF5B3FA6),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final user = ref.watch(currentUserProvider);
    final email = user?.email ?? 'your email';

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final viewInsets = MediaQuery.of(context).viewInsets;

            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(
                left: 24.0,
                right: 24.0,
                top: 16.0,
                bottom: viewInsets.bottom + 24.0,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 16.0,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Top actions
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              key: const Key('verify_email_back_button'),
                              icon: const Icon(Icons.arrow_back_rounded),
                              color: colors.text,
                              onPressed: () => context.go(RoutePaths.login),
                            ),
                            IconButton(
                              key: const Key('verify_email_signout_icon'),
                              icon: const Icon(Icons.logout_rounded),
                              color: colors.textMuted,
                              tooltip: 'Sign Out',
                              onPressed: () async {
                                await ref
                                    .read(authNotifierProvider.notifier)
                                    .signOut();
                                if (context.mounted) {
                                  context.go(RoutePaths.login);
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 4.0),

                        // Envelope Icon Tile
                        Center(
                          child: IconTile(
                            icon: Icons.mark_email_read_rounded,
                            size: 58.0,
                            iconSize: 30.0,
                            backgroundColor: colors.softLavender,
                            iconColor: colors.primary,
                          ),
                        ),
                        const SizedBox(height: 12.0),

                        // Headers
                        Text(
                          'Check your inbox',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 22.0,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: colors.text,
                          ),
                        ),
                        const SizedBox(height: 2.0),
                        // Text for tests looking for 'Verify your email address'
                        Text(
                          'Verify your email address',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(height: 6.0),
                        Text(
                          'We sent a verification link to $email',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 13.5,
                            color: colors.textMuted,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 14.0),

                        // Card Actions
                        PressableCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18.0,
                            vertical: 16.0,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Primary "I've verified my email" button
                              VeritasButton(
                                key: const Key('verify_email_check_button'),
                                text: "I've verified my email",
                                height: 50.0,
                                isLoading: _isChecking,
                                leadingIcon: Icons.verified_rounded,
                                onPressed:
                                    _isChecking ? null : _checkVerification,
                              ),
                              const SizedBox(height: 10.0),

                              // Secondary "Resend email" button with 60s cooldown in coral
                              VeritasButton(
                                key: const Key('verify_email_resend_button'),
                                text: _cooldownSeconds > 0
                                    ? 'Resend available in ${_cooldownSeconds}s'
                                    : 'Resend Verification Email',
                                height: 50.0,
                                variant: VeritasButtonVariant.soft,
                                leadingIcon: Icons.send_rounded,
                                onPressed:
                                    _cooldownSeconds > 0 ? null : _resendEmail,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12.0),

                        // InfoNote: "Open the link in the email, then tap the button above."
                        const InfoNote(
                          text:
                              'Open the link in the email, then tap the button above.',
                          icon: Icons.touch_app_outlined,
                        ),
                        const SizedBox(height: 8.0),

                        // Change email
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44.0),
                            child: TextButton.icon(
                              key: const Key('verify_email_change_email_button'),
                              onPressed: _showChangeEmailDialog,
                              icon: Icon(
                                Icons.edit_outlined,
                                size: 16,
                                color: colors.primary,
                              ),
                              label: Text(
                                'Change email address',
                                style: TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 14.0,
                                  fontWeight: FontWeight.w700,
                                  color: colors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Sign out
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44.0),
                            child: TextButton(
                              key: const Key('verify_email_signout_button'),
                              onPressed: () async {
                                await ref
                                    .read(authNotifierProvider.notifier)
                                    .signOut();
                                if (context.mounted) {
                                  context.go(RoutePaths.login);
                                }
                              },
                              child: Text(
                                'Sign out',
                                style: TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 14.0,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ChangeEmailDialog extends ConsumerStatefulWidget {
  const _ChangeEmailDialog();

  @override
  ConsumerState<_ChangeEmailDialog> createState() => _ChangeEmailDialogState();
}

class _ChangeEmailDialogState extends ConsumerState<_ChangeEmailDialog> {
  late final TextEditingController _emailController;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return AlertDialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: const Text(
        'Change Email Address',
        style: TextStyle(
          fontFamily: 'Nunito',
          fontWeight: FontWeight.w800,
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Enter your new email address. A verification link will be sent to confirm.',
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 13,
                color: colors.textMuted,
              ),
            ),
            const SizedBox(height: 16),
            VeritasTextField(
              fieldKey: const Key('change_email_dialog_field'),
              controller: _emailController,
              labelText: 'NEW EMAIL ADDRESS',
              hintText: 'name@example.com',
              keyboardType: TextInputType.emailAddress,
              prefixIcon: const Icon(Icons.email_outlined),
              validator: AuthValidators.validateEmail,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            'Cancel',
            style: TextStyle(
              fontFamily: 'Nunito',
              color: colors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          key: const Key('change_email_dialog_submit'),
          onPressed: () async {
            if (_formKey.currentState!.validate()) {
              final success = await ref
                  .read(authNotifierProvider.notifier)
                  .updateEmail(_emailController.text.trim());
              if (context.mounted) {
                Navigator.of(context).pop(success);
              }
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Update',
            style: TextStyle(
              fontFamily: 'Nunito',
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
