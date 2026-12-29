import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/core/theme/verdict_colors.dart';
import 'package:veritas/features/saved/presentation/providers/saved_reports_provider.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/depth_card.dart';
import 'package:veritas/shared/widgets/offline_banner.dart';
import 'package:veritas/shared/widgets/shimmer_skeleton.dart';
import 'package:veritas/shared/widgets/verdict_chip.dart';

class SavedReportsScreen extends ConsumerStatefulWidget {
  const SavedReportsScreen({super.key});

  @override
  ConsumerState<SavedReportsScreen> createState() => _SavedReportsScreenState();
}

class _SavedReportsScreenState extends ConsumerState<SavedReportsScreen> {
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
      ref.read(savedReportsNotifierProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(savedReportsNotifierProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final verdictColors = context.verdictColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved Reports'),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: AppBackground()),
          SafeArea(
            child: Column(
              children: [
                const OfflineBannerWidget(),

                // Search Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: DepthCard(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    borderRadius: AppTokens.radius16,
                    enableTilt: false,
                    child: TextField(
                      key: const Key('saved_search_field'),
                      controller: _searchController,
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Search saved reports...',
                        hintStyle: TextStyle(
                          color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                          fontSize: 13,
                        ),
                        prefixIcon: const Icon(Icons.search, size: 20, color: AppTokens.tealAccent),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  ref.read(savedReportsNotifierProvider.notifier).setSearchQuery('');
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
                          ref.read(savedReportsNotifierProvider.notifier).setSearchQuery(val.trim()),
                    ),
                  ),
                ),

                // Main List
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => ref.read(savedReportsNotifierProvider.notifier).loadInitial(),
                    child: _buildBody(context, state, verdictColors, isDark),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    SavedReportsState state,
    VerdictColors verdictColors,
    bool isDark,
  ) {
    if (state.isLoading && state.items.isEmpty) {
      return ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: 4,
        itemBuilder: (_, __) => const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: ShimmerSkeleton(width: double.infinity, height: 110, borderRadius: AppTokens.radius16),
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
                onPressed: () => ref.read(savedReportsNotifierProvider.notifier).loadInitial(),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.items.isEmpty) {
      return const Center(
        child: SingleChildScrollView(
          physics: AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bookmark_border_rounded, size: 54, color: Color(0xFF94A3B8)),
              SizedBox(height: 16),
              Text(
                'No saved reports yet',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 6),
              Text(
                'Tap the bookmark icon on any verification result to access it quickly here.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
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
                  ? const CircularProgressIndicator(strokeWidth: 2, color: AppTokens.tealAccent)
                  : TextButton.icon(
                      onPressed: () => ref.read(savedReportsNotifierProvider.notifier).loadMore(),
                      icon: const Icon(Icons.expand_more, size: 18),
                      label: const Text('Load More Saved Reports'),
                    ),
            ),
          );
        }

        final item = state.items[index];
        return _buildSavedCard(context, item, verdictColors, isDark);
      },
    );
  }

  Widget _buildSavedCard(
    BuildContext context,
    VerificationDetail item,
    VerdictColors verdictColors,
    bool isDark,
  ) {
    final verdict = (item.verdict ?? 'UNSUPPORTED').toUpperCase();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DepthCard(
        key: Key('saved_card_${item.id}'),
        padding: const EdgeInsets.all(16),
        borderRadius: AppTokens.radius18,
        enableTilt: true,
        onTap: () {
          context.push('${RoutePaths.verificationResult}/${item.id}', extra: item);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    item.title ?? item.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.3),
                  ),
                ),
                const SizedBox(width: 8),
                VerdictChip(verdict: verdict, compact: true),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              item.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.fact_check_outlined, size: 14, color: isDark ? Colors.grey : const Color(0xFF64748B)),
                const SizedBox(width: 4),
                Text(
                  '${item.claimCount} claims',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                ),
                const SizedBox(width: 12),
                Icon(Icons.verified_outlined, size: 14, color: isDark ? Colors.grey : const Color(0xFF64748B)),
                const SizedBox(width: 4),
                Text(
                  '${item.evidenceCoverage.toInt()}% coverage',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                ),
                const Spacer(),
                IconButton(
                  key: Key('unsave_button_${item.id}'),
                  icon: const Icon(Icons.bookmark_rounded, size: 20, color: AppTokens.tealAccent),
                  tooltip: 'Remove from saved',
                  onPressed: () => ref.read(savedReportsNotifierProvider.notifier).unSave(item.id),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

