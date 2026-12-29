import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/veritas_button.dart';
import 'package:veritas/shared/widgets/veritas_logo_widget.dart';

class ProgressScreen extends ConsumerStatefulWidget {
  final String jobId;
  final String? initialVerificationId;

  const ProgressScreen({
    super.key,
    required this.jobId,
    this.initialVerificationId,
  });

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen>
    with SingleTickerProviderStateMixin {
  bool _hasNavigated = false;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  static const List<String> _stages = [
    'Preparing',
    'Extracting claims',
    'Resolving context',
    'Searching evidence',
    'Checking contradictions',
    'Analyzing sources',
    'Generating report',
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    if (!WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      _pulseController.repeat(reverse: true);
    }

    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _checkAutoNavigate(JobProgress progress) {
    if (progress.isCompleted && !_hasNavigated) {
      _hasNavigated = true;
      final targetId = progress.verificationId ?? widget.initialVerificationId;
      if (targetId != null && targetId.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            context.pushReplacement('${RoutePaths.verificationResult}/$targetId');
          }
        });
      }
    }
  }

  int _calculateActiveStageIndex(JobProgress progress) {
    final rawStage = progress.stage?.toLowerCase() ?? '';
    if (rawStage.contains('extract')) return 1;
    if (rawStage.contains('resolv') || rawStage.contains('context')) return 2;
    if (rawStage.contains('search') || rawStage.contains('retriev')) return 3;
    if (rawStage.contains('contradict') || rawStage.contains('stance')) return 4;
    if (rawStage.contains('analyz') || rawStage.contains('source')) return 5;
    if (rawStage.contains('report') || rawStage.contains('final') || progress.progress >= 90) return 6;

    final p = progress.progress;
    if (p < 15) return 0;
    if (p < 30) return 1;
    if (p < 45) return 2;
    if (p < 65) return 3;
    if (p < 80) return 4;
    if (p < 92) return 5;
    return 6;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final progressAsync = ref.watch(jobProgressStreamProvider(widget.jobId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verifying Text'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Cancel & Return to Dashboard',
            onPressed: () => context.go(RoutePaths.dashboard),
          ),
        ],
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: AppBackground()),
          SafeArea(
            child: progressAsync.when(
              data: (progress) {
                _checkAutoNavigate(progress);

                if (progress.isFailed) {
                  return _buildFailedView(context, progress, isDark);
                }

                return _buildProgressView(context, progress, isDark);
              },
              loading: () => _buildInitialLoadingView(context, isDark),
              error: (error, _) => _buildErrorView(context, error, isDark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressView(BuildContext context, JobProgress progress, bool isDark) {
    final progressFraction = (progress.progress / 100.0).clamp(0.05, 1.0);
    final stageMsg = progress.stageMessage ?? 'Processing verification job...';
    final activeStageIndex = _calculateActiveStageIndex(progress);
    final primaryColor = isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Hero Header Card with Gauge & percentage
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            decoration: BoxDecoration(
              color: isDark ? AppTokens.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(AppTokens.radius24),
              border: Border.all(
                color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
              ),
              boxShadow: isDark ? AppTokens.elevationL1Dark : AppTokens.elevationL1Light,
            ),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 124,
                      height: 124,
                      child: CircularProgressIndicator(
                        value: progressFraction,
                        strokeWidth: 8,
                        backgroundColor: isDark ? const Color(0xFF1E2438) : const Color(0xFFEDEBF5),
                        color: primaryColor,
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const VeritasLogoWidget(size: 34),
                        const SizedBox(height: 4),
                        Text(
                          '${progress.progress.toInt()}%',
                          key: const Key('progress_percentage_text'),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: primaryColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Real Stage Message
                Text(
                  stageMsg,
                  key: const Key('progress_stage_message'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
                if (progress.stage != null && progress.stage!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppTokens.radius8),
                      border: Border.all(color: primaryColor.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      progress.stage!,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: primaryColor,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  'Multi-agent cross-examination in progress.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                  ),
                ),
                const SizedBox(height: 16),

                // Bottom Progress Bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppTokens.radius8),
                  child: LinearProgressIndicator(
                    value: progressFraction,
                    minHeight: 6,
                    backgroundColor: isDark ? const Color(0xFF1E2438) : const Color(0xFFEDEBF5),
                    color: primaryColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Vertical Stage Timeline
          Container(
            padding: const EdgeInsets.all(AppTokens.space20),
            decoration: BoxDecoration(
              color: isDark ? AppTokens.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(AppTokens.radius20),
              border: Border.all(
                color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
              ),
              boxShadow: isDark ? AppTokens.elevationL1Dark : AppTokens.elevationL1Light,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.timeline_rounded, size: 18, color: primaryColor),
                    const SizedBox(width: 8),
                    const Text(
                      'PIPELINE EXECUTION STAGES',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: AppTokens.textMutedLight,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                ...List.generate(_stages.length, (index) {
                  final name = _stages[index];
                  final isPassed = index < activeStageIndex;
                  final isActive = index == activeStageIndex;
                  final isLast = index == _stages.length - 1;

                  Color dotColor;
                  Color textColor;
                  FontWeight fontWeight;

                  if (isPassed) {
                    dotColor = AppTokens.verdictGreen;
                    textColor = isDark ? Colors.white : const Color(0xFF0F172A);
                    fontWeight = FontWeight.w600;
                  } else if (isActive) {
                    dotColor = primaryColor;
                    textColor = primaryColor;
                    fontWeight = FontWeight.w800;
                  } else {
                    dotColor = isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1);
                    textColor = isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
                    fontWeight = FontWeight.w500;
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Step Icon + Line
                      Column(
                        children: [
                          AnimatedBuilder(
                            animation: _pulseAnimation,
                            builder: (context, child) {
                              return Transform.scale(
                                scale: isActive ? _pulseAnimation.value : 1.0,
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: isPassed
                                        ? AppTokens.verdictGreen.withValues(alpha: 0.16)
                                        : (isActive ? primaryColor.withValues(alpha: 0.16) : Colors.transparent),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: dotColor,
                                      width: isActive ? 2.5 : 1.5,
                                    ),
                                  ),
                                  child: Center(
                                    child: isPassed
                                        ? const Icon(Icons.check_rounded, size: 14, color: AppTokens.verdictGreen)
                                        : (isActive
                                            ? Container(
                                                width: 8,
                                                height: 8,
                                                decoration: BoxDecoration(
                                                  color: primaryColor,
                                                  shape: BoxShape.circle,
                                                ),
                                              )
                                            : null),
                                  ),
                                ),
                              );
                            },
                          ),
                          if (!isLast)
                            Container(
                              width: 2,
                              height: 24,
                              color: isPassed
                                  ? AppTokens.verdictGreen.withValues(alpha: 0.4)
                                  : (isDark ? const Color(0xFF1E2438) : const Color(0xFFEDEBF5)),
                            ),
                        ],
                      ),
                      const SizedBox(width: 14),

                      // Step Label
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2, bottom: 14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  name,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: fontWeight,
                                    color: textColor,
                                  ),
                                ),
                              ),
                              if (isActive)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: primaryColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'ACTIVE',
                                    style: TextStyle(
                                      color: primaryColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Text(
            'Job ID: ${widget.jobId.substring(0, widget.jobId.length > 12 ? 12 : widget.jobId.length)}...',
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF94A3B8),
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFailedView(BuildContext context, JobProgress progress, bool isDark) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTokens.verdictRed.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(color: AppTokens.verdictRed.withValues(alpha: 0.3)),
              ),
              child: const Icon(Icons.error_outline_rounded, color: AppTokens.verdictRed, size: 54),
            ),
            const SizedBox(height: 24),
            const Text(
              'Verification Failed',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Text(
              progress.errorMessage ?? 'An unexpected failure occurred during evidence retrieval or claim processing.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Color(0xFF64748B), height: 1.4),
            ),
            const SizedBox(height: 32),
            Row(
              children: [
                Expanded(
                  child: VeritasButton(
                    variant: VeritasButtonVariant.secondary,
                    text: 'Dashboard',
                    onPressed: () => context.go(RoutePaths.dashboard),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: VeritasButton(
                    key: const Key('progress_retry_button'),
                    variant: VeritasButtonVariant.primary,
                    text: 'Retry',
                    leadingIcon: Icons.refresh_rounded,
                    onPressed: () {
                      ref.invalidate(jobProgressStreamProvider(widget.jobId));
                      context.pushReplacement(RoutePaths.verify);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInitialLoadingView(BuildContext context, bool isDark) {
    final primaryColor = isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: primaryColor),
          const SizedBox(height: 16),
          Text(
            'Connecting to verification pipeline...',
            style: TextStyle(color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView(BuildContext context, Object error, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppTokens.verdictAmber, size: 48),
            const SizedBox(height: 16),
            const Text(
              'Could not connect to job stream',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            VeritasButton(
              text: 'Reconnect',
              onPressed: () => ref.invalidate(jobProgressStreamProvider(widget.jobId)),
            ),
          ],
        ),
      ),
    );
  }
}
