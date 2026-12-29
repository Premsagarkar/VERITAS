import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/core/theme/verdict_colors.dart';
import 'package:veritas/features/reports/presentation/widgets/export_menu_bottom_sheet.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/shared/widgets/animated_counter.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/confidence_ring.dart';
import 'package:veritas/shared/widgets/shimmer_skeleton.dart';
import 'package:veritas/shared/widgets/verdict_chip.dart';

class VerificationResultScreen extends ConsumerStatefulWidget {
  final String verificationId;
  final VerificationDetail? initialData;

  const VerificationResultScreen({
    super.key,
    required this.verificationId,
    this.initialData,
  });

  @override
  ConsumerState<VerificationResultScreen> createState() => _VerificationResultScreenState();
}

class _VerificationResultScreenState extends ConsumerState<VerificationResultScreen> {
  bool? _isSaved;
  bool _isSaving = false;

  Future<void> _toggleSave(bool currentSaved) async {
    setState(() => _isSaving = true);
    try {
      final repo = ref.read(verificationRepositoryProvider);
      final newStatus = await repo.toggleSaveVerification(widget.verificationId, !currentSaved);
      if (mounted) {
        setState(() {
          _isSaved = newStatus;
          _isSaving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(newStatus ? 'Saved to Bookmarks' : 'Removed from Bookmarks'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String _formatDate(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return 'Recent';
    try {
      final dt = DateTime.parse(rawDate);
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
    } catch (_) {
      return 'Recent';
    }
  }

  String _formatType(String? type) {
    switch (type?.toLowerCase()) {
      case 'document':
      case 'pdf':
        return 'Document';
      case 'screenshot':
      case 'ocr':
      case 'image':
        return 'Screenshot';
      case 'citation':
        return 'Citation';
      case 'text':
      default:
        return 'AI response';
    }
  }

  @override
  Widget build(BuildContext context) {
    final verdictColors = context.verdictColors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (widget.initialData != null &&
        (widget.initialData!.claims.isNotEmpty || widget.initialData!.claimCount == 0)) {
      return _buildContent(context, widget.initialData!, verdictColors, isDark);
    }

    final verifAsync = ref.watch(verificationDetailProvider(widget.verificationId));

    return verifAsync.when(
      data: (verif) => _buildContent(context, verif, verdictColors, isDark),
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Verification Report')),
        body: Stack(
          children: [
            const Positioned.fill(child: AppBackground()),
            ListView(
              padding: const EdgeInsets.all(AppTokens.space16),
              children: const [
                ShimmerSkeleton(width: double.infinity, height: 180, borderRadius: AppTokens.radius24),
                SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: ShimmerSkeleton(width: double.infinity, height: 80, borderRadius: AppTokens.radius14)),
                    SizedBox(width: 8),
                    Expanded(child: ShimmerSkeleton(width: double.infinity, height: 80, borderRadius: AppTokens.radius14)),
                    SizedBox(width: 8),
                    Expanded(child: ShimmerSkeleton(width: double.infinity, height: 80, borderRadius: AppTokens.radius14)),
                  ],
                ),
                SizedBox(height: 16),
                ShimmerSkeleton(width: double.infinity, height: 110, borderRadius: AppTokens.radius16),
                SizedBox(height: 14),
                ShimmerSkeleton(width: double.infinity, height: 95, borderRadius: AppTokens.radius16),
              ],
            ),
          ],
        ),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Verification Report')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, size: 48, color: AppTokens.verdictRed),
                const SizedBox(height: 16),
                Text('Could not load report: $e', textAlign: TextAlign.center),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => ref.invalidate(verificationDetailProvider(widget.verificationId)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    VerificationDetail verif,
    VerdictColors verdictColors,
    bool isDark,
  ) {
    final isSaved = _isSaved ?? verif.saved;
    final overallVerdict = (verif.verdict ?? 'UNSUPPORTED').toUpperCase();

    Color verdictColor;
    if (overallVerdict == 'SUPPORTED') {
      verdictColor = verdictColors.supported;
    } else if (overallVerdict == 'CONTRADICTED') {
      verdictColor = verdictColors.contradicted;
    } else {
      verdictColor = verdictColors.unsupported;
    }

    final dateStr = _formatDate(verif.createdAt);
    final typeStr = _formatType(verif.type);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Container(
          margin: const EdgeInsets.only(left: 12),
          alignment: Alignment.center,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
        actions: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              key: const Key('result_export_button'),
              icon: const Icon(Icons.download_rounded, color: Colors.white, size: 20),
              tooltip: 'Export',
              onPressed: () => ExportMenuBottomSheet.show(context, verif),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              key: const Key('result_save_button'),
              icon: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Icon(
                      isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                      color: isSaved ? AppTokens.coralAccent : Colors.white,
                      size: 20,
                    ),
              tooltip: isSaved ? 'Bookmarked' : 'Save Report',
              onPressed: _isSaving ? null : () => _toggleSave(isSaved),
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: AppBackground()),
          ListView(
            padding: EdgeInsets.zero,
            physics: const BouncingScrollPhysics(),
            children: [
              // 1. Gradient Header with rounded translucent back button, title, and meta line
              Container(
                padding: EdgeInsets.fromLTRB(
                  16,
                  MediaQuery.of(context).padding.top + kToolbarHeight + 8,
                  16,
                  36,
                ),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF2E1F63), Color(0xFF5B3FA6)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Verdict chip
                      Row(
                        children: [
                          VerdictChip(verdict: overallVerdict),
                          // Hidden text finder compatibility
                          Opacity(
                            opacity: 0.0,
                            child: SizedBox(
                              width: 0,
                              height: 0,
                              child: Text(overallVerdict, key: const Key('result_overall_verdict')),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Title
                      Text(
                        verif.title ?? verif.text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Meta line: claims, date, type
                      Builder(
                        builder: (context) {
                          final n = verif.claimCount > 0 ? verif.claimCount : verif.claims.length;
                          final claimWord = n == 1 ? 'claim' : 'claims';
                          return Text(
                            '$n $claimWord · $dateStr · $typeStr',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

              // 2. Body card overlapping the header with rounded top corners
              Transform.translate(
                offset: const Offset(0, -20),
                child: Container(
                    decoration: BoxDecoration(
                      color: isDark ? AppTokens.surfaceDark : Colors.white,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      boxShadow: isDark ? AppTokens.elevationL3Dark : AppTokens.elevationL3Light,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Overall score ring (coverage & trust)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF0F121F) : const Color(0xFFF9F8FD),
                            borderRadius: BorderRadius.circular(AppTokens.radius18),
                            border: Border.all(
                              color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              // Trust / Confidence Ring
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ConfidenceRing(
                                    score: verif.confidenceScore ?? 0.0,
                                    size: 64,
                                    strokeWidth: 6,
                                    color: verdictColor,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${((verif.confidenceScore ?? 0.0) * 100).toInt()}% Confidence',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                              Container(
                                width: 1,
                                height: 50,
                                color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                              ),
                              // Evidence Coverage Ring
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ConfidenceRing(
                                    score: (verif.evidenceCoverage / 100.0).clamp(0.0, 1.0),
                                    size: 64,
                                    strokeWidth: 6,
                                    color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Claims Corroborated',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                                  ),
                                  Builder(
                                    builder: (context) {
                                      final total = verif.claimCount > 0 ? verif.claimCount : verif.claims.length;
                                      final word = total == 1 ? 'claim' : 'claims';
                                      return Text(
                                        '${verif.supportedCount} of $total $word corroborated',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Verdict Count Row
                        Row(
                          children: [
                            Expanded(
                              child: _buildVerdictCountTile(
                                label: 'Supported',
                                count: verif.supportedCount,
                                color: verdictColors.supported,
                                isDark: isDark,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildVerdictCountTile(
                                label: 'Contradicted',
                                count: verif.contradictedCount,
                                color: verdictColors.contradicted,
                                isDark: isDark,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildVerdictCountTile(
                                label: 'Unsupported',
                                count: verif.unsupportedCount,
                                color: verdictColors.unsupported,
                                isDark: isDark,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Overall verdict rule: SUPPORTED when all verified claims are supported; CONTRADICTED when contradicted without support; UNSUPPORTED when mixed or uncorroborated.',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // "Evidence Conflict Detected" banner when applicable
                        if (verif.conflict) ...[
                          Container(
                            key: const Key('result_conflict_banner'),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: AppTokens.verdictAmber.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(AppTokens.radius14),
                              border: Border.all(
                                color: AppTokens.verdictAmber.withValues(alpha: 0.35),
                              ),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.warning_amber_rounded, color: AppTokens.verdictAmber, size: 22),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Evidence Conflict Detected',
                                        style: TextStyle(
                                          color: Color(0xFFB45309),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Both corroborating and refuting evidence exist across authoritative sources.',
                                        style: TextStyle(
                                          color: Color(0xFF92400E),
                                          fontSize: 11,
                                          height: 1.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Primary "Export PDF" Button + JSON/CSV/Share actions
                        Container(
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: AppTokens.primaryGradient,
                            borderRadius: BorderRadius.circular(AppTokens.radius14),
                            boxShadow: AppTokens.indigoGlowShadow,
                          ),
                          child: FilledButton.icon(
                            key: const Key('result_export_pdf_button'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppTokens.radius14),
                              ),
                            ),
                            onPressed: () => ExportMenuBottomSheet.show(context, verif),
                            icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white, size: 18),
                            label: const Text(
                              'Export PDF',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Secondary actions: JSON / CSV / Share
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TextButton.icon(
                              onPressed: () => ExportMenuBottomSheet.show(context, verif),
                              icon: const Icon(Icons.code_rounded, size: 15),
                              label: const Text('JSON', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed: () => ExportMenuBottomSheet.show(context, verif),
                              icon: const Icon(Icons.table_chart_outlined, size: 15),
                              label: const Text('CSV', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed: () => ExportMenuBottomSheet.show(context, verif),
                              icon: const Icon(Icons.share_outlined, size: 15),
                              label: const Text('Share', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // Claims List Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'CLAIMS',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                                color: AppTokens.textMutedLight,
                              ),
                            ),
                            Text(
                              '${verif.claims.length} ${verif.claims.length == 1 ? 'claim' : 'claims'}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Claims list or clear message when no checkable claims exist
                        if (verif.claims.isEmpty)
                          Container(
                            key: const Key('no_claims_message'),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF0F121F) : const Color(0xFFF9F8FD),
                              borderRadius: BorderRadius.circular(AppTokens.radius16),
                              border: Border.all(
                                color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  color: verdictColors.unsupported,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    (verif.explanation != null &&
                                            verif.explanation!.trim().isNotEmpty &&
                                            verif.explanation != 'Verification completed.')
                                        ? verif.explanation!
                                        : 'No checkable factual claim found. Enter full sentences.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.35,
                                      color: isDark
                                          ? AppTokens.textSecondaryDark
                                          : AppTokens.textSecondaryLight,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          if (verif.documentSummary != null) ...[
                          _buildDocumentSummaryCard(verif.documentSummary!, isDark),
                          const SizedBox(height: 16),
                        ],
                        ...verif.claims.map((claim) => _buildClaimRow(context, claim, verdictColors, isDark)),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVerdictCountTile({
    required String label,
    required int count,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F121F) : const Color(0xFFF9F8FD),
        borderRadius: BorderRadius.circular(AppTokens.radius14),
        border: Border.all(
          color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
        ),
      ),
      child: Column(
        children: [
          AnimatedCounter(
            value: count,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaimRow(
    BuildContext context,
    ClaimModel claim,
    VerdictColors verdictColors,
    bool isDark,
  ) {
    final verdict = claim.verdict.toUpperCase();
    Color verdictColor;
    IconData checkboxIcon;

    if (verdict == 'SUPPORTED') {
      verdictColor = verdictColors.supported;
      checkboxIcon = Icons.check_box_rounded;
    } else if (verdict == 'CONTRADICTED') {
      verdictColor = verdictColors.contradicted;
      checkboxIcon = Icons.disabled_by_default_rounded;
    } else if (verdict == 'RATE_LIMITED') {
      verdictColor = verdictColors.unsupported;
      checkboxIcon = Icons.hourglass_disabled_rounded;
    } else {
      verdictColor = verdictColors.unsupported;
      checkboxIcon = Icons.help_outline_rounded;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: isDark ? const Color(0xFF0F121F) : const Color(0xFFF9F8FD),
        borderRadius: BorderRadius.circular(AppTokens.radius16),
        child: InkWell(
          key: Key('claim_card_${claim.id}'),
          borderRadius: BorderRadius.circular(AppTokens.radius16),
          onTap: () {
            context.push(
              RoutePaths.claimDetail,
              extra: claim,
            );
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTokens.radius16),
              border: Border.all(
                color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Verdict-coloured checkbox-style icon
                Icon(
                  checkboxIcon,
                  color: verdictColor,
                  size: 22,
                ),
                const SizedBox(width: 12),

                // Claim text + confidence %
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        claim.resolvedClaim.isNotEmpty ? claim.resolvedClaim : claim.originalClaim,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      if (claim.explanation != null && claim.explanation!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          claim.explanation!,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      if (claim.pageNumber != null || claim.citationStatus != null) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (claim.pageNumber != null)
                              Text(
                                'Page ${claim.pageNumber}${claim.paragraphIndex != null ? " • Para ${claim.paragraphIndex}" : ""}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF4F46E5)),
                              ),
                            if (claim.citationStatus != null)
                              Text(
                                '• Cite: ${claim.citationStatus}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF0D9488)),
                              ),
                            if (claim.sourceAvailability != null && claim.sourceAvailability != 'NOT_APPLICABLE')
                              Text(
                                '• ${claim.sourceAvailability}',
                                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            '${(claim.confidenceScore * 100).toInt()}% confidence',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: verdictColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '· ${verdict.toLowerCase()}',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Chevron to the claim detail
                Icon(
                  Icons.chevron_right_rounded,
                  color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDocumentSummaryCard(Map<String, dynamic> summary, bool isDark) {
    final pages = summary['pageCount'] ?? 1;
    final layout = summary['layoutMode'] ?? 'single-column';
    final ocrUsed = summary['ocrUsed'] == true;
    final refs = summary['referencesCount'] ?? 0;
    final validRefs = summary['validReferences'] ?? 0;
    final resolvedRefs = summary['resolvedReferencesCount'] ?? 0;
    final invRefs = summary['invalidReferences'] ?? 0;
    final unresolvedRefs = summary['unresolvedReferencesCount'] ?? 0;
    final missingRefs = summary['missingReferencesCount'] ?? 0;
    final uncitedClaims = summary['uncitedClaimsCount'] ?? 0;
    final dupsRemoved = summary['duplicatesRemoved'] ?? 0;
    final nonFactualFiltered = summary['nonFactualFilteredCount'] ?? 0;
    final warnings = (summary['extractionWarnings'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();

    return Container(
      key: const Key('document_summary_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(AppTokens.radius16),
        border: Border.all(
          color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'DOCUMENT ANALYSIS SUMMARY',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              Text('Pages: $pages', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              Text('Layout: $layout', style: const TextStyle(fontSize: 12)),
              Text('OCR: ${ocrUsed ? "Used" : "Selectable Text"}', style: const TextStyle(fontSize: 12)),
              Text(
                'Refs: $refs (supported: $validRefs, resolved: $resolvedRefs, invalid: $invRefs, unresolved: $unresolvedRefs, missing: $missingRefs)',
                style: const TextStyle(fontSize: 12),
              ),
              Text('Uncited claims: $uncitedClaims', style: const TextStyle(fontSize: 12)),
              if (dupsRemoved > 0)
                Text('Duplicates merged: $dupsRemoved', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              if (nonFactualFiltered > 0)
                Text('Predictions/Opinions filtered: $nonFactualFiltered', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
          if (warnings.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final w in warnings.take(3))
              Text(
                '• $w',
                style: const TextStyle(fontSize: 11.5, color: Color(0xFFB45309)),
              ),
          ],
        ],
      ),
    );
  }
}
