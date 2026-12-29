import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/theme_extensions.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/features/auth/utils/auth_validators.dart';
import 'package:veritas/shared/widgets/pressable_card.dart';
import 'package:veritas/shared/widgets/veritas_button.dart';
import 'package:veritas/shared/widgets/veritas_text_field.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String? _emailTypoSuggestion;
  double _passwordStrength = 0.0;
  String _strengthLabel = '';
  Color _strengthColor = Colors.transparent;

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_checkForEmailTypo);
    _passwordController.addListener(_updatePasswordStrength);
  }

  void _checkForEmailTypo() {
    final suggestion = AuthValidators.suggestEmailTypo(_emailController.text);
    if (suggestion != _emailTypoSuggestion) {
      setState(() {
        _emailTypoSuggestion = suggestion;
      });
    }
  }

  void _updatePasswordStrength() {
    final pass = _passwordController.text;
    if (pass.isEmpty) {
      setState(() {
        _passwordStrength = 0.0;
        _strengthLabel = '';
        _strengthColor = Colors.transparent;
      });
      return;
    }

    int score = 0;
    if (pass.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(pass)) score++;
    if (RegExp(r'[0-9]').hasMatch(pass)) score++;
    if (RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(pass)) score++;

    double strength = score / 4.0;
    String label;
    Color color;

    if (score <= 1) {
      label = 'Weak';
      color = const Color(0xFFD64545);
    } else if (score == 2 || score == 3) {
      label = 'Medium';
      color = const Color(0xFFD99A2B);
    } else {
      label = 'Strong';
      color = const Color(0xFF2E9D5B);
    }

    setState(() {
      _passwordStrength = strength;
      _strengthLabel = label;
      _strengthColor = color;
    });
  }

  @override
  void dispose() {
    _emailController.removeListener(_checkForEmailTypo);
    _passwordController.removeListener(_updatePasswordStrength);
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  bool _isSubmitting = false;

  Future<void> _handleRegister() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      final result =
          await ref.read(authNotifierProvider.notifier).signUpWithDetails(
                name: _nameController.text.trim(),
                email: _emailController.text.trim(),
                password: _passwordController.text,
              );

      if (!mounted) return;

      if (result.success) {
        if (result.syncPending) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Account created. Syncing your profile...'),
              duration: Duration(seconds: 3),
            ),
          );
        }
        context.go(RoutePaths.dashboard);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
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
                        // Back Navigation
                        Align(
                          alignment: Alignment.centerLeft,
                          child: IconButton(
                            key: const Key('register_back_button'),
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
                        const SizedBox(height: 8.0),

                        // Simple Header
                        Text(
                          'Create your account',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 26.0,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: colors.text,
                          ),
                        ),
                        const SizedBox(height: 6.0),
                        Text(
                          'Verify AI answers with evidence',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 14.5,
                            color: colors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 24.0),

                        // Error Banner
                        if (authState.errorMessage != null) ...[
                          Container(
                            key: const Key('register_error_banner'),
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

                        // Registration Form Card
                        PressableCard(
                          padding: const EdgeInsets.all(22.0),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Full Name
                                VeritasTextField(
                                  key: const Key('register_name_field'),
                                  controller: _nameController,
                                  labelText: 'FULL NAME',
                                  hintText: 'Jane Doe',
                                  prefixIcon: Icon(
                                    Icons.person_outline_rounded,
                                    size: 20.0,
                                    color: colors.textMuted,
                                  ),
                                  textCapitalization: TextCapitalization.words,
                                  validator: AuthValidators.validateName,
                                ),
                                const SizedBox(height: 18.0),

                                // Email
                                VeritasTextField(
                                  key: const Key('register_email_field'),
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

                                // Email Typo Hint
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
                                const SizedBox(height: 18.0),

                                // Password
                                VeritasTextField(
                                  key: const Key('register_password_field'),
                                  controller: _passwordController,
                                  labelText: 'PASSWORD',
                                  hintText: 'Create strong password',
                                  prefixIcon: Icon(
                                    Icons.lock_outline_rounded,
                                    size: 20.0,
                                    color: colors.textMuted,
                                  ),
                                  obscureText: true,
                                  validator: AuthValidators.validatePassword,
                                ),

                                // Password Strength Meter
                                if (_passwordController.text.isNotEmpty) ...[
                                  const SizedBox(height: 8.0),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(4),
                                          child: LinearProgressIndicator(
                                            value: _passwordStrength,
                                            backgroundColor: colors.softLavender,
                                            valueColor: AlwaysStoppedAnimation(
                                              _strengthColor,
                                            ),
                                            minHeight: 4.0,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10.0),
                                      Text(
                                        _strengthLabel,
                                        style: TextStyle(
                                          fontFamily: 'Nunito',
                                          fontSize: 12.0,
                                          fontWeight: FontWeight.w700,
                                          color: _strengthColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 18.0),

                                // Confirm Password
                                VeritasTextField(
                                  key: const Key('register_confirm_password_field'),
                                  controller: _confirmPasswordController,
                                  labelText: 'CONFIRM PASSWORD',
                                  hintText: 'Re-enter password',
                                  prefixIcon: Icon(
                                    Icons.lock_clock_outlined,
                                    size: 20.0,
                                    color: colors.textMuted,
                                  ),
                                  obscureText: true,
                                  validator: (value) =>
                                      AuthValidators.validateConfirmPassword(
                                    value,
                                    _passwordController.text,
                                  ),
                                ),
                                const SizedBox(height: 24.0),

                                // Create Account Submit Button
                                VeritasButton(
                                  key: const Key('register_submit_button'),
                                  text: 'Create Account',
                                  height: 56.0,
                                  isLoading: isLoading || _isSubmitting,
                                  onPressed: _isSubmitting || isLoading
                                      ? null
                                      : _handleRegister,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20.0),

                        // Link to Sign In
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Already have an account? ',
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
                                key: const Key('register_login_link'),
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
                                  'Sign In',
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
