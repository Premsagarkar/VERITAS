import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/theme_extensions.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/features/auth/utils/auth_validators.dart';
import 'package:veritas/shared/widgets/info_note.dart';
import 'package:veritas/shared/widgets/pressable_card.dart';
import 'package:veritas/shared/widgets/veritas_button.dart';
import 'package:veritas/shared/widgets/veritas_text_field.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  String? _emailTypoSuggestion;

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_checkForEmailTypo);
  }

  void _checkForEmailTypo() {
    final suggestion = AuthValidators.suggestEmailTypo(_emailController.text);
    if (suggestion != _emailTypoSuggestion) {
      setState(() {
        _emailTypoSuggestion = suggestion;
      });
    }
  }

  @override
  void dispose() {
    _emailController.removeListener(_checkForEmailTypo);
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _handleReset() async {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    final success = await ref
        .read(authNotifierProvider.notifier)
        .sendPasswordReset(email);

    if (!mounted) return;

    if (success) {
      context.go(
        '${RoutePaths.passwordResetConfirmation}?email=${Uri.encodeComponent(email)}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final authState = ref.watch(authNotifierProvider);
    final isLoading = authState.status == AuthStatus.loading;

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
                        // Back Link
                        Align(
                          alignment: Alignment.centerLeft,
                          child: IconButton(
                            key: const Key('forgot_password_back_button'),
                            icon: const Icon(Icons.arrow_back_rounded),
                            color: colors.text,
                            onPressed: () {
                              ref
                                  .read(authNotifierProvider.notifier)
                                  .clearError();
                              context.go(RoutePaths.login);
                            },
                          ),
                        ),
                        const SizedBox(height: 12.0),

                        // Lock Icon in a lavender circle
                        Center(
                          child: Container(
                            width: 76.0,
                            height: 76.0,
                            decoration: BoxDecoration(
                              color: colors.softLavender,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: colors.border,
                                width: 1.5,
                              ),
                            ),
                            child: Icon(
                              Icons.lock_reset_rounded,
                              size: 38.0,
                              color: colors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20.0),

                        // Title & Helper Text
                        Text(
                          'Forgot your password?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 24.0,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: colors.text,
                          ),
                        ),
                        const SizedBox(height: 8.0),
                        Text(
                          'Enter your email address and we will send you a link to reset your password.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 14.5,
                            color: colors.textMuted,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 24.0),

                        // Error Banner
                        if (authState.errorMessage != null) ...[
                          Container(
                            key: const Key('forgot_password_error_banner'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16.0,
                              vertical: 12.0,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFBECEC),
                              borderRadius: BorderRadius.circular(14.0),
                              border: Border.all(
                                color: const Color(0xFFD64545).withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  color: Color(0xFFD64545),
                                  size: 18.0,
                                ),
                                const SizedBox(width: 10.0),
                                Expanded(
                                  child: Text(
                                    AuthValidators.friendlyErrorMessage(
                                      authState.errorMessage,
                                    ),
                                    style: const TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 13.0,
                                      color: Color(0xFFD64545),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16.0),
                        ],

                        // Card with Email field and Send button
                        PressableCard(
                          padding: const EdgeInsets.all(22.0),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                VeritasTextField(
                                  key: const Key('forgot_password_email_field'),
                                  controller: _emailController,
                                  labelText: 'EMAIL ADDRESS',
                                  hintText: 'name@example.com',
                                  prefixIcon: Icon(
                                    Icons.email_outlined,
                                    size: 20.0,
                                    color: colors.textMuted,
                                  ),
                                  keyboardType: TextInputType.emailAddress,
                                  autocorrect: false,
                                  validator: AuthValidators.validateEmail,
                                ),

                                if (_emailTypoSuggestion != null) ...[
                                  const SizedBox(height: 6.0),
                                  GestureDetector(
                                    onTap: () {
                                      _emailController.text =
                                          _emailTypoSuggestion!;
                                      _emailController.selection =
                                          TextSelection.fromPosition(
                                        TextPosition(
                                          offset: _emailController.text.length,
                                        ),
                                      );
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: 4.0),
                                      child: Text(
                                        'Did you mean $_emailTypoSuggestion?',
                                        style: TextStyle(
                                          fontFamily: 'Nunito',
                                          fontSize: 12.0,
                                          fontWeight: FontWeight.w600,
                                          color: colors.accentCoral,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 20.0),

                                VeritasButton(
                                  key: const Key('forgot_password_submit_button'),
                                  text: 'Send Reset Link',
                                  height: 56.0,
                                  isLoading: isLoading,
                                  onPressed: _handleReset,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20.0),

                        // InfoNote
                        const InfoNote(
                          text:
                              "Check your spam folder if you don't see the email within 5 minutes.",
                          icon: Icons.mark_email_unread_outlined,
                        ),
                        const SizedBox(height: 20.0),

                        // Remember your password? Login
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Remember your password? ',
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                                color: colors.textMuted,
                              ),
                            ),
                            ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 44.0),
                              child: TextButton(
                                onPressed: () {
                                  ref
                                      .read(authNotifierProvider.notifier)
                                      .clearError();
                                  context.go(RoutePaths.login);
                                },
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6.0,
                                    vertical: 4.0,
                                  ),
                                ),
                                child: Text(
                                  'Login',
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: colors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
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
