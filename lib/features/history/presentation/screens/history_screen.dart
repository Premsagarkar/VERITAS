import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/core/theme/verdict_colors.dart';
import 'package:veritas/features/history/presentation/providers/history_provider.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/confirm_dialog.dart';
import 'package:veritas/shared/widgets/offline_banner.dart';
import 'package:veritas/shared/widgets/shimmer_skeleton.dart';
import 'package:veritas/shared/widgets/verdict_chip.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  final bool isEmbedded;
  const HistoryScreen({super.key, this.isEmbedded = false});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      ref.read(historyNotifierProvider.notifier).loadMore();
    }
  }

  Future<bool> _confirmAndDelete(VerificationDetail item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => const ConfirmDialog(
        title: 'Delete Verification?',
        message: 'Delete this verification? This action cannot be undone.',
        confirmText: 'Delete',
        cancelText: 'Cancel',
        isDestructive: true,
        confirmKey: Key('confirm_delete_button'),
      ),
    );

    if (confirmed == true && mounted) {
      final success = await ref.read(historyNotifierProvider.notifier).deleteVerification(item.id);
      if (!mounted) return true;
      if (!success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to delete verification. Restored item.'),
            backgroundColor: AppTokens.verdictRed,
          ),
        );
        return false;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Verification deleted successfully.')),
        );
        return true;
      }
    }
    return false;
  }

  Future<void> _selectDateRange() async {
    final currentRange = ref.read(historyNotifierProvider).dateRange;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: currentRange,
    );

    if (picked != null) {
      ref.read(historyNotifierProvider.notifier).setDateRange(picked);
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
    final state = ref.watch(historyNotifierProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final verdictColors = context.verdictColors;

    final content = Stack(
      children: [
        const Positioned.fill(child: AppBackground()),
        SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const OfflineBannerWidget(),

              // If embedded, provide in-line header; otherwise AppBar handles it
              if (widget.isEmbedded)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Verification History',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      IconButton(
                        key: const Key('history_saved_reports_button'),
                        icon: const Icon(Icons.bookmark_outline_rounded),
                        tooltip: 'Saved Reports',
                        onPressed: () => context.push(RoutePaths.savedReports),
                      ),
                    ],
                  ),
                ),

              // 1. Search Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? AppTokens.surfaceDark : Colors.white,
                    borderRadius: BorderRadius.circular(AppTokens.radius16),
                    border: Border.all(
                      color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                    ),
                    boxShadow: isDark ? AppTokens.elevationL1Dark : AppTokens.elevationL1Light,
                  ),
                  child: TextField(
                    key: const Key('history_search_field'),
                    controller: _searchController,
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Search claims, sources, or keywords...',
                      hintStyle: TextStyle(
                        color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                        fontSize: 13,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                ref.read(historyNotifierProvider.notifier).setSearchQuery('');
                              },
                            )
                          : null,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                    ),
                    onSubmitted: (val) =>
                        ref.read(historyNotifierProvider.notifier).setSearchQuery(val.trim()),
                  ),
                ),
              ),

              // 2. Filter & Sort Row
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    // Sort Dropdown
                    PopupMenuButton<String>(
                      key: const Key('history_sort_button'),
                      initialValue: state.sortBy,
                      onSelected: (val) =>
                          ref.read(historyNotifierProvider.notifier).setSortBy(val),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: isDark ? AppTokens.surfaceDark : Colors.white,
                          borderRadius: BorderRadius.circular(AppTokens.radius12),
                          border: Border.all(
                            color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.sort_rounded, size: 16, color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo),
                            const SizedBox(width: 6),
                            Text(
                              'Sort: ${_sortLabel(state.sortBy)}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(value: 'newest', child: Text('Newest First')),
                        const PopupMenuItem(value: 'oldest', child: Text('Oldest First')),
                        const PopupMenuItem(value: 'confidence', child: Text('Highest Confidence')),
                        const PopupMenuItem(value: 'claims', child: Text('Most Claims')),
                      ],
                    ),
                    const SizedBox(width: 8),

                    // Verdict Filters
                    _buildFilterChip(
                      label: 'All',
                      isSelected: state.selectedVerdict == null && state.selectedType == null,
                      onSelected: () {
                        ref.read(historyNotifierProvider.notifier).setVerdictFilter(null);
                        ref.read(historyNotifierProvider.notifier).setTypeFilter(null);
                      },
                    ),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      label: 'Supported',
                      isSelected: state.selectedVerdict == 'SUPPORTED',
                      selectedColor: verdictColors.supportedContainer,
                      labelColor: verdictColors.supported,
                      onSelected: () =>
                          ref.read(historyNotifierProvider.notifier).setVerdictFilter('SUPPORTED'),
                    ),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      label: 'Contradicted',
                      isSelected: state.selectedVerdict == 'CONTRADICTED',
                      selectedColor: verdictColors.contradictedContainer,
                      labelColor: verdictColors.contradicted,
                      onSelected: () =>
                          ref.read(historyNotifierProvider.notifier).setVerdictFilter('CONTRADICTED'),
                    ),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      label: 'Unsupported',
                      isSelected: state.selectedVerdict == 'UNSUPPORTED',
                      selectedColor: verdictColors.unsupportedContainer,
                      labelColor: verdictColors.unsupported,
                      onSelected: () =>
                          ref.read(historyNotifierProvider.notifier).setVerdictFilter('UNSUPPORTED'),
                    ),
                    const SizedBox(width: 8),

                    // Type Filters
                    _buildFilterChip(
                      label: 'Documents',
                      isSelected: state.selectedType == 'document',
                      onSelected: () =>
                          ref.read(historyNotifierProvider.notifier).setTypeFilter('document'),
                    ),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      label: 'Screenshots',
                      isSelected: state.selectedType == 'screenshot',
                      onSelected: () =>
                          ref.read(historyNotifierProvider.notifier).setTypeFilter('screenshot'),
                    ),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      label: 'Citations',
                      isSelected: state.selectedType == 'citation',
                      onSelected: () =>
                          ref.read(historyNotifierProvider.notifier).setTypeFilter('citation'),
                    ),
                    const SizedBox(width: 8),

                    // Date Range Picker
                    ActionChip(
                      avatar: Icon(
                        Icons.date_range_rounded,
                        size: 16,
                        color: state.dateRange != null ? (isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo) : null,
                      ),
                      label: Text(
                        state.dateRange == null
                            ? 'Date Range'
                            : '${state.dateRange!.start.month}/${state.dateRange!.start.day} - ${state.dateRange!.end.month}/${state.dateRange!.end.day}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: state.dateRange != null ? (isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo) : null,
                        ),
                      ),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radius12)),
                      onPressed: _selectDateRange,
                    ),
                    if (state.dateRange != null) ...[
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 16),
                        tooltip: 'Clear date filter',
                        onPressed: () =>
                            ref.read(historyNotifierProvider.notifier).setDateRange(null),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // 3. Verifications List / Empty / Loading
              Expanded(
                child: RefreshIndicator(
                  color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                  onRefresh: () => ref.read(historyNotifierProvider.notifier).loadInitial(),
                  child: _buildBody(context, state, verdictColors, isDark),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (widget.isEmbedded) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verification History'),
        actions: [
          IconButton(
            key: const Key('history_saved_reports_button'),
            icon: const Icon(Icons.bookmark_outline_rounded),
            tooltip: 'Saved Reports',
            onPressed: () => context.push(RoutePaths.savedReports),
          ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildBody(
    BuildContext context,
    HistoryState state,
    VerdictColors verdictColors,
    bool isDark,
  ) {
    if (state.isLoading && state.items.isEmpty) {
      return ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: 4,
        itemBuilder: (_, __) => const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: ShimmerSkeleton(width: double.infinity, height: 140, borderRadius: AppTokens.radius18),
        ),
      );
    }

    if (state.errorMessage != null && state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, color: AppTokens.verdictRed, size: 48),
              const SizedBox(height: 12),
              Text(
                state.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                ),
                onPressed: () => ref.read(historyNotifierProvider.notifier).loadInitial(),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.items.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: isDark ? AppTokens.surfaceDark : AppTokens.lavenderSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.history_toggle_off_rounded,
                  size: 48,
                  color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'No verifications found',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Try adjusting your search query, clearing active filters, or verify a new text.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                ),
              ),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () {
                  _searchController.clear();
                  ref.read(historyNotifierProvider.notifier).setSearchQuery('');
                  ref.read(historyNotifierProvider.notifier).setVerdictFilter(null);
                  ref.read(historyNotifierProvider.notifier).setTypeFilter(null);
                  ref.read(historyNotifierProvider.notifier).setStatusFilter(null);
                  ref.read(historyNotifierProvider.notifier).setDateRange(null);
                },
                icon: const Icon(Icons.clear_all_rounded, size: 18),
                label: const Text('Reset All Filters'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: state.items.length + (state.hasMore ? 1 : 0),
      itemBuilder: (ctx, index) {
        if (index == state.items.length) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: state.isLoadingMore
                  ? CircularProgressIndicator(
                      strokeWidth: 2,
                      color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                    )
                  : TextButton.icon(
                      onPressed: () => ref.read(historyNotifierProvider.notifier).loadMore(),
                      icon: const Icon(Icons.expand_more_rounded, size: 18),
                      label: const Text('Load More Verifications'),
                    ),
            ),
          );
        }

        final item = state.items[index];
        return _buildReportCard(context, item, verdictColors, isDark);
      },
    );
  }

  Widget _buildReportCard(
    BuildContext context,
    VerificationDetail item,
    VerdictColors verdictColors,
    bool isDark,
  ) {
    final verdict = (item.verdict ?? 'UNSUPPORTED').toUpperCase();

    // Verdict gradient for the top banner
    LinearGradient bannerGradient;
    Color verdictPrimaryColor;
    if (verdict == 'SUPPORTED') {
      verdictPrimaryColor = verdictColors.supported;
      bannerGradient = const LinearGradient(
        colors: [Color(0xFF2E9D5B), Color(0xFF1B733E)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    } else if (verdict == 'CONTRADICTED') {
      verdictPrimaryColor = verdictColors.contradicted;
      bannerGradient = const LinearGradient(
        colors: [Color(0xFFD64545), Color(0xFFA82828)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    } else {
      verdictPrimaryColor = verdictColors.unsupported;
      bannerGradient = const LinearGradient(
        colors: [Color(0xFFD99A2B), Color(0xFFB57718)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    }

    final typeLabel = _formatType(item.type);
    final dateLabel = _formatDate(item.createdAt);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Dismissible(
        key: Key('dismissible_${item.id}'),
        direction: DismissDirection.horizontal,
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.endToStart) {
            // Delete
            return await _confirmAndDelete(item);
          } else {
            // Save/Bookmark
            final messenger = ScaffoldMessenger.of(context);
            await ref.read(historyNotifierProvider.notifier).toggleSave(item.id);
            if (mounted) {
              messenger.showSnackBar(
                SnackBar(
                  content: Text(item.saved ? 'Removed bookmark' : 'Saved to Bookmarks'),
                  duration: const Duration(seconds: 1),
                ),
              );
            }
            return false;
          }
        },
        background: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: AppTokens.verdictGreen,
            borderRadius: BorderRadius.circular(AppTokens.radius18),
          ),
          child: const Row(
            children: [
              Icon(Icons.bookmark_rounded, color: Colors.white, size: 24),
              SizedBox(width: 8),
              Text('Save Report', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        secondaryBackground: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: AppTokens.verdictRed,
            borderRadius: BorderRadius.circular(AppTokens.radius18),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text('Delete', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              SizedBox(width: 8),
              Icon(Icons.delete_outline_rounded, color: Colors.white, size: 24),
            ],
          ),
        ),
        child: Container(
          key: Key('history_card_${item.id}'),
          decoration: BoxDecoration(
            color: isDark ? AppTokens.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(AppTokens.radius18),
            border: Border.all(
              color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
            ),
            boxShadow: isDark ? AppTokens.elevationL1Dark : AppTokens.elevationL1Light,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTokens.radius18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Top Gradient Banner colored by dominant verdict with type pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(gradient: bannerGradient),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Type pill
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.layers_outlined, size: 12, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              typeLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Verdict pill
                      VerdictChip(verdict: verdict, compact: true),
                    ],
                  ),
                ),

                // 2. Card Content
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      Text(
                        item.title ?? item.text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // "N claims · date"
                      Text(
                        '${item.claimCount} claims · $dateLabel',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Real Evidence Coverage Progress Bar
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Evidence Coverage',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                                ),
                              ),
                              Text(
                                '${item.evidenceCoverage.toInt()}%',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: verdictPrimaryColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (item.evidenceCoverage / 100.0).clamp(0.0, 1.0),
                              minHeight: 5,
                              backgroundColor: isDark ? const Color(0xFF1E2438) : const Color(0xFFEDEBF5),
                              color: verdictPrimaryColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Actions Row: Soft "View report" button + Bookmark + Delete
                      Row(
                        children: [
                          // Soft "View report" button
                          InkWell(
                            borderRadius: BorderRadius.circular(AppTokens.radius10),
                            onTap: () {
                              context.push('${RoutePaths.verificationResult}/${item.id}', extra: item);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: (isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo)
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(AppTokens.radius10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'View report',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 13,
                                    color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Spacer(),

                          // Save / Bookmark Icon Button
                          IconButton(
                            key: Key('history_save_button_${item.id}'),
                            icon: Icon(
                              item.saved ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
                              size: 20,
                              color: item.saved ? (isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo) : const Color(0xFF94A3B8),
                            ),
                            tooltip: item.saved ? 'Remove bookmark' : 'Bookmark report',
                            onPressed: () => ref.read(historyNotifierProvider.notifier).toggleSave(item.id),
                          ),

                          // Delete Icon Button
                          IconButton(
                            key: Key('history_delete_button_${item.id}'),
                            icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppTokens.verdictRed),
                            tooltip: 'Delete verification',
                            onPressed: () => _confirmAndDelete(item),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    Color? selectedColor,
    Color? labelColor,
    required VoidCallback onSelected,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
          color: isSelected && labelColor != null ? labelColor : null,
        ),
      ),
      selected: isSelected,
      selectedColor: selectedColor ?? (isDark ? AppTokens.brandIndigoLight.withValues(alpha: 0.22) : AppTokens.lavenderSoft),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radius12)),
      onSelected: (_) => onSelected(),
    );
  }

  String _sortLabel(String key) {
    switch (key) {
      case 'oldest':
        return 'Oldest';
      case 'confidence':
        return 'Confidence';
      case 'claims':
        return 'Claims';
      case 'newest':
      default:
        return 'Newest';
    }
  }
}
