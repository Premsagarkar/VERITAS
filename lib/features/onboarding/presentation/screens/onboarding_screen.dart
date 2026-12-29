import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/features/settings/presentation/providers/settings_provider.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/depth_card.dart';
import 'package:veritas/shared/widgets/verdict_chip.dart';
import 'package:veritas/shared/widgets/veritas_button.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<OnboardingItem> _items = const [
    OnboardingItem(
      step: 'STEP 1: CLAIM EXTRACTION',
      title: 'Verify AI-Generated Text',
      subtitle:
          'Decompose complex LLM outputs into atomic, testable claims to identify hallucinations before you trust them.',
      icon: Icons.psychology_alt_rounded,
      accentColor: Color(0xFF0D9488),
    ),
    OnboardingItem(
      step: 'STEP 2: EVIDENCE RETRIEVAL',
      title: 'Multi-Source Evidence Search',
      subtitle:
          'Automatically search and cross-reference verified web sources, scientific databases, and document repositories.',
      icon: Icons.travel_explore_rounded,
      accentColor: Color(0xFF0284C7),
    ),
    OnboardingItem(
      step: 'STEP 3: VERDICT ENGINE',
      title: 'Deterministic Verdicts',
      subtitle:
          'Transparent, rule-based classification into Supported, Contradicted, or Unsupported with zero hallucinated confidence.',
      icon: Icons.verified_rounded,
      accentColor: Color(0xFF10B981),
      showVerdictDemo: true,
    ),
    OnboardingItem(
      step: 'STEP 4: AUDIT & EXPORT',
      title: 'Audit Trails & PDF Reports',
      subtitle:
          'Generate professional, tamper-evident verification audit reports with clickable citations ready for export and sharing.',
      icon: Icons.picture_as_pdf_rounded,
      accentColor: Color(0xFF6366F1),
    ),
  ];

  Future<void> _completeOnboarding({required String destination}) async {
    await ref.read(onboardingCompletedProvider.notifier).setCompleted(true);
    if (!mounted) return;
    context.go(destination);
  }

  void _onNext() {
    if (_currentPage < _items.length - 1) {
      _pageController.nextPage(
        duration: AppTokens.durationSlow,
        curve: AppTokens.curveEaseOut,
      );
    } else {
      _completeOnboarding(destination: RoutePaths.register);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isLastPage = _currentPage == _items.length - 1;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Top Navigation Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark ? AppTokens.surfaceDark : AppTokens.borderLight,
                        borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                        border: Border.all(
                          color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                        ),
                      ),
                      child: Text(
                        '${_currentPage + 1} / ${_items.length}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                        ),
                      ),
                    ),
                    if (!isLastPage)
                      TextButton(
                        key: const Key('onboarding_skip_button'),
                        onPressed: () => _completeOnboarding(destination: RoutePaths.login),
                        child: Text(
                          'Skip',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                          ),
                        ),
                      )
                    else
                      const SizedBox(width: 48, height: 36),
                  ],
                ),
              ),

              // Main PageView
              Expanded(
                child: PageView.builder(
                  key: const Key('onboarding_pageview'),
                  controller: _pageController,
                  itemCount: _items.length,
                  onPageChanged: (index) {
                    setState(() {
                      _currentPage = index;
                    });
                  },
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    return _buildPage(context, item, isDark);
                  },
                ),
              ),

              // Indicators and Bottom Controls
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Animated Pill Page Indicators
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          _items.length,
                          (index) => AnimatedContainer(
                            duration: AppTokens.durationBase,
                            curve: AppTokens.curveEaseOut,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            height: 6,
                            width: _currentPage == index ? 28 : 8,
                            decoration: BoxDecoration(
                              color: _currentPage == index
                                  ? (isDark ? AppTokens.tealBright : AppTokens.brandIndigo)
                                  : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                              borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Primary Button (Get Started or Next)
                      VeritasButton(
                        key: isLastPage
                            ? const Key('onboarding_get_started_button')
                            : const Key('onboarding_next_button'),
                        text: isLastPage ? 'Get Started' : 'Continue',
                        trailingIcon: isLastPage ? Icons.arrow_forward_rounded : null,
                        onPressed: _onNext,
                      ),
                      const SizedBox(height: 10),

                      // Already have an account? Sign In
                      TextButton(
                        key: const Key('onboarding_sign_in_button'),
                        onPressed: () => _completeOnboarding(destination: RoutePaths.login),
                        child: RichText(
                          text: TextSpan(
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                            ),
                            children: [
                              const TextSpan(text: 'Already have an account? '),
                              TextSpan(
                                text: 'Sign In',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? AppTokens.tealBright : AppTokens.brandIndigo,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPage(BuildContext context, OnboardingItem item, bool isDark) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 3D Tilt Illustration Card
              DepthCard(
                borderRadius: AppTokens.radius24,
                padding: const EdgeInsets.all(AppTokens.space24),
                enableTilt: true,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        item.accentColor.withValues(alpha: isDark ? 0.25 : 0.15),
                        item.accentColor.withValues(alpha: isDark ? 0.08 : 0.04),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: item.accentColor.withValues(alpha: isDark ? 0.45 : 0.25),
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    item.icon,
                    size: 56,
                    color: item.accentColor,
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Step Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: item.accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                  border: Border.all(
                    color: item.accentColor.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  item.step,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: item.accentColor,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Title
              Text(
                item.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: isDark ? AppTokens.textPrimaryDark : AppTokens.textPrimaryLight,
                ),
              ),
              const SizedBox(height: 10),

              // Subtitle
              Text(
                item.subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                ),
              ),

              // Verdict Demo visual for screen 3
              if (item.showVerdictDemo) ...[
                const SizedBox(height: 20),
                const Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    VerdictChip(verdict: 'SUPPORTED', compact: true),
                    VerdictChip(verdict: 'CONTRADICTED', compact: true),
                    VerdictChip(verdict: 'UNSUPPORTED', compact: true),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class OnboardingItem {
  final String step;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final bool showVerdictDemo;

  const OnboardingItem({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    this.showVerdictDemo = false,
  });
}
