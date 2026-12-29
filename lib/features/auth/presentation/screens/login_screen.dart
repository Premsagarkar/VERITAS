import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/theme_extensions.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/features/auth/utils/auth_validators.dart';
import 'package:veritas/shared/widgets/curved_header.dart';
import 'package:veritas/shared/widgets/pressable_card.dart';
import 'package:veritas/shared/widgets/veritas_button.dart';
import 'package:veritas/shared/widgets/veritas_text_field.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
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
    _passwordController.dispose();
    super.dispose();
  }

  bool _isSubmitting = false;

  Future<void> _handleLogin() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      final success = await ref.read(authNotifierProvider.notifier).signIn(
            _emailController.text.trim(),
            _passwordController.text,
          );

      if (!mounted) return;

      if (success) {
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
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewInsets = MediaQuery.of(context).viewInsets;

          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.only(
              bottom: viewInsets.bottom + 24.0,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Curved Gradient Header
                  GestureDetector(
                    key: const Key('login_header_to_settings'),
                    onTap: () => context.push(RoutePaths.settings),
                    child: const CurvedHeader(
                      wordmark: 'VERITAS',
                      title: 'Welcome back',
                      subtitle: 'Sign in to continue verifying',
                    ),
                  ),

                  // 2. Main Auth Content
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460.0),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24.0,
                          vertical: 20.0,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Error Banner
                            if (authState.errorMessage != null) ...[
                              Container(
                                key: const Key('login_error_banner'),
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

                            // Card containing input fields and primary actions
                            PressableCard(
                              padding: const EdgeInsets.all(22.0),
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    // Email Field
                                    VeritasTextField(
                                      key: const Key('login_email_field'),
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

                                    // Email typo suggestion chip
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

                                    // Password Field
                                    VeritasTextField(
                                      key: const Key('login_password_field'),
                                      controller: _passwordController,
                                      labelText: 'PASSWORD',
                                      hintText: 'Enter your password',
                                      prefixIcon: Icon(
                                        Icons.lock_outline_rounded,
                                        size: 20.0,
                                        color: colors.textMuted,
                                      ),
                                      obscureText: true,
                                      validator: (value) {
                                        if (value == null || value.isEmpty) {
                                          return 'Please enter your password';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 6.0),

                                    // Forgot Password Link
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minHeight: 44.0,
                                        ),
                                        child: TextButton(
                                          key: const Key('login_forgot_password_button'),
                                          onPressed: () {
                                            ref
                                                .read(authNotifierProvider.notifier)
                                                .clearError();
                                            context.go(RoutePaths.forgotPassword);
                                          },
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8.0,
                                              vertical: 4.0,
                                            ),
                                          ),
                                          child: Text(
                                            'Forgot password?',
                                            style: TextStyle(
                                              fontFamily: 'Nunito',
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: colors.primary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 16.0),

                                    // Sign In Primary Button
                                    VeritasButton(
                                      key: const Key('login_submit_button'),
                                      text: 'Sign In',
                                      height: 56.0,
                                      isLoading: isLoading || _isSubmitting,
                                      onPressed: _isSubmitting || isLoading
                                          ? null
                                          : _handleLogin,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 24.0),

                            // Footer: Don't have an account? Sign Up
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  "Don't have an account? ",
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
                                    key: const Key('login_register_link'),
                                    onPressed: () {
                                      ref
                                          .read(authNotifierProvider.notifier)
                                          .clearError();
                                      context.go(RoutePaths.register);
                                    },
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6.0,
                                        vertical: 4.0,
                                      ),
                                    ),
                                    child: Text(
                                      'Sign Up',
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
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
