import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/motion/motion.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/core/theme/verdict_colors.dart';
import 'package:veritas/features/auth/domain/models/user_profile.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/features/auth/presentation/providers/profile_provider.dart';
import 'package:veritas/features/auth/presentation/screens/profile_screen.dart';
import 'package:veritas/features/history/presentation/screens/history_screen.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/shared/widgets/animated_counter.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/floating_nav_bar.dart';
import 'package:veritas/shared/widgets/gradient_avatar.dart';
import 'package:veritas/shared/widgets/icon_tile.dart';
import 'package:veritas/shared/widgets/offline_banner.dart';
import 'package:veritas/shared/widgets/shimmer_skeleton.dart';
import 'package:veritas/shared/widgets/veritas_logo_widget.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  int _currentIndex = 0;

  void _onTabTapped(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _DashboardHomeTab(
            onOpenProfile: () => _onTabTapped(2),
            onOpenHistory: () => _onTabTapped(1),
          ),
          const HistoryScreen(isEmbedded: true),
          const ProfileScreen(isEmbedded: true),
        ],
      ),
      bottomNavigationBar: FloatingNavBar(
        currentIndex: _currentIndex,
        onTap: _onTabTapped,
        items: const [
          FloatingNavItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: 'Home',
            key: Key('bottom_nav_home'),
          ),
          FloatingNavItem(
            icon: Icons.history_rounded,
            activeIcon: Icons.history_rounded,
            label: 'History',
            key: Key('bottom_nav_history'),
          ),
          FloatingNavItem(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: 'Profile',
            key: Key('bottom_nav_profile'),
          ),
        ],
      ),
    );
  }
}

class _DashboardHomeTab extends ConsumerStatefulWidget {
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenHistory;

  const _DashboardHomeTab({
    required this.onOpenProfile,
    required this.onOpenHistory,
  });

  @override
  ConsumerState<_DashboardHomeTab> createState() => _DashboardHomeTabState();
}

class _DashboardHomeTabState extends ConsumerState<_DashboardHomeTab> {
  String _selectedFilter = 'All';

  String _formatDate(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return 'Recent';
    try {
      final dt = DateTime.parse(rawDate);
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return '${months[dt.month - 1]} ${dt.day}';
    } catch (_) {
      return 'Recent';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final verdictColors = context.verdictColors;

    final user = ref.watch(currentUserProvider);
    final profileAsync = ref.watch(userProfileProvider);
    final recentVerifsAsync = ref.watch(recentVerificationsProvider);

    final fullName = profileAsync.value?.name ?? user?.displayName ?? 'Veritas User';
    final isAdmin = user?.isAdmin == true || profileAsync.value?.isAdmin == true;

    return Stack(
      children: [
        const Positioned.fill(child: AppBackground()),
        SafeArea(
          child: RefreshIndicator(
            color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
            onRefresh: () async {
              ref.invalidate(recentVerificationsProvider);
              ref.invalidate(userProfileProvider);
            },
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              children: [
                const OfflineBannerWidget(),

                // 1. App Bar Header Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        VeritasLogoWidget(size: 26),
                        SizedBox(width: 8),
                        Text(
                          'VERITAS',
                          style: TextStyle(
                            letterSpacing: 2,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isAdmin)
                          IconButton(
                            key: const Key('dashboard_admin_button'),
                            icon: const Icon(Icons.admin_panel_settings_outlined),
                            tooltip: 'Admin Console',
                            onPressed: () => context.push(RoutePaths.admin),
                          ),
                        IconButton(
                          key: const Key('dashboard_history_button'),
                          icon: const Icon(Icons.history_rounded),
                          tooltip: 'Verification History',
                          onPressed: () => context.push(RoutePaths.history),
                        ),
                        IconButton(
                          key: const Key('dashboard_saved_button'),
                          icon: const Icon(Icons.bookmark_outline_rounded),
                          tooltip: 'Saved Reports',
                          onPressed: () => context.push(RoutePaths.savedReports),
                        ),
                        IconButton(
                          key: const Key('dashboard_profile_button'),
                          icon: const Icon(Icons.account_circle_outlined),
                          tooltip: 'Account Profile',
                          onPressed: () => context.push(RoutePaths.profile),
                        ),
                        IconButton(
                          key: const Key('dashboard_settings_button'),
                          icon: const Icon(Icons.settings_outlined),
                          tooltip: 'Settings',
                          onPressed: () => context.go(RoutePaths.settings),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 2. Greeting Row: "Hi, <first name> 👋" with "Ready to verify?" and gradient initials avatar
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hi, $fullName 👋',
                            key: const Key('dashboard_greeting_text'),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Ready to verify?',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Gradient initials avatar that opens Profile
                    GestureDetector(
                      onTap: widget.onOpenProfile,
                      child: Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: isDark ? AppTokens.primaryGradient : AppTokens.primaryGradient,
                          boxShadow: isDark ? AppTokens.indigoGlowShadow : null,
                        ),
                        child: GradientAvatar(
                          name: fullName,
                          size: 44,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // 3. Featured Section: Horizontally scrolling gradient action cards
                SizedBox(
                  height: 168,
                  child: recentVerifsAsync.maybeWhen(
                    data: (items) => _buildFeaturedCards(context, isDark, items.length, isAdmin: isAdmin),
                    orElse: () => _buildFeaturedCards(context, isDark, 0, isAdmin: isAdmin),
                  ),
                ),
                const SizedBox(height: 20),

                // 4. Stats Row: Total verifications, Supported reports, Contradicted reports, Unsupported reports
                profileAsync.when(
                  data: (profile) {
                    var stats = profile?.stats ?? const VerificationStats();
                    final loadedVerifs = recentVerifsAsync.asData?.value ?? const [];
                    if (stats.totalVerifications == 0 && loadedVerifs.isNotEmpty) {
                      stats = VerificationStats(
                        totalVerifications: loadedVerifs.length,
                        supportedCount: loadedVerifs.where((v) => (v.verdict ?? '').toUpperCase() == 'SUPPORTED').length,
                        contradictedCount: loadedVerifs.where((v) => (v.verdict ?? '').toUpperCase() == 'CONTRADICTED').length,
                        unsupportedCount: loadedVerifs.where((v) => (v.verdict ?? '').toUpperCase() == 'UNSUPPORTED').length,
                      );
                    }
                    return Row(
                      children: [
                        Expanded(
                          child: _buildStatTile(
                            title: 'Total',
                            value: stats.totalVerifications,
                            isDark: isDark,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildStatTile(
                            title: 'Supported',
                            value: stats.supportedCount,
                            valueColor: verdictColors.supported,
                            isDark: isDark,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildStatTile(
                            title: 'Contradicted',
                            value: stats.contradictedCount,
                            valueColor: verdictColors.contradicted,
                            isDark: isDark,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildStatTile(
                            title: 'Unsupported',
                            value: stats.unsupportedCount,
                            valueColor: verdictColors.unsupported,
                            isDark: isDark,
                          ),
                        ),
                      ],
                    );
                  },
                  loading: () => Row(
                    children: List.generate(
                      4,
                      (i) => const Expanded(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: ShimmerSkeleton(height: 64, borderRadius: AppTokens.radius14),
                        ),
                      ),
                    ),
                  ),
                  error: (_, __) => Row(
                    children: [
                      Expanded(child: _buildStatTile(title: 'Total', value: 0, isDark: isDark)),
                      const SizedBox(width: 8),
                      Expanded(child: _buildStatTile(title: 'Supported', value: 0, valueColor: verdictColors.supported, isDark: isDark)),
                      const SizedBox(width: 8),
                      Expanded(child: _buildStatTile(title: 'Contradicted', value: 0, valueColor: verdictColors.contradicted, isDark: isDark)),
                      const SizedBox(width: 8),
                      Expanded(child: _buildStatTile(title: 'Unsupported', value: 0, valueColor: verdictColors.unsupported, isDark: isDark)),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // 5. Filter Chips Row: All, Supported, Contradicted, Unsupported
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'RECENT VERIFICATIONS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: AppTokens.textMutedLight,
                      ),
                    ),
                    TextButton(
                      key: const Key('dashboard_view_all_history_button'),
                      onPressed: widget.onOpenHistory,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'See all',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('All', isDark),
                      const SizedBox(width: 8),
                      _buildFilterChip('Supported', isDark, activeColor: verdictColors.supported),
                      const SizedBox(width: 8),
                      _buildFilterChip('Contradicted', isDark, activeColor: verdictColors.contradicted),
                      const SizedBox(width: 8),
                      _buildFilterChip('Unsupported', isDark, activeColor: verdictColors.unsupported),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 6. Recent verifications list with IconTile, coverage %, date, staggered entrance
                recentVerifsAsync.when(
                  data: (items) {
                    var filtered = items;
                    if (_selectedFilter != 'All') {
                      filtered = items
                          .where((v) => (v.verdict ?? '').toUpperCase() == _selectedFilter.toUpperCase())
                          .toList();
                    }

                    if (filtered.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                        decoration: BoxDecoration(
                          color: isDark ? AppTokens.surfaceDark : Colors.white,
                          borderRadius: BorderRadius.circular(AppTokens.radius18),
                          border: Border.all(
                            color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                          ),
                        ),
                        child: Center(
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF1E2438) : AppTokens.lavenderSoft,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.history_rounded,
                                  size: 30,
                                  color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                                ),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'No verifications yet',
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _selectedFilter == 'All'
                                    ? 'Tap "Verify AI response" to corroborate your first text.'
                                    : 'No recent reports match the "$_selectedFilter" verdict filter.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                                ),
                              ),
                              const SizedBox(height: 14),
                              OutlinedButton.icon(
                                key: const Key('dashboard_empty_verify_button'),
                                onPressed: () => context.push(RoutePaths.verify),
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: const Text('Verify New Response'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: List.generate(filtered.length, (index) {
                        final v = filtered[index];
                        return StaggeredEntrance(
                          index: index,
                          child: _buildRecentItemTile(context, v, verdictColors, isDark),
                        );
                      }),
                    );
                  },
                  loading: () => Column(
                    children: List.generate(
                      3,
                      (i) => const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: ShimmerSkeleton(height: 74, borderRadius: AppTokens.radius16),
                      ),
                    ),
                  ),
                  error: (err, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('Could not load recent verifications: $err', style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, bool isDark, {Color? activeColor}) {
    final isSelected = _selectedFilter == label;
    final primaryColor = activeColor ?? (isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo);

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilter = label;
        });
      },
      child: AnimatedContainer(
        duration: AppTokens.durationFast,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? primaryColor.withValues(alpha: 0.16)
              : (isDark ? AppTokens.surfaceDark : Colors.white),
          borderRadius: BorderRadius.circular(AppTokens.radiusPill),
          border: Border.all(
            color: isSelected
                ? primaryColor
                : (isDark ? AppTokens.borderDark : AppTokens.borderLight),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected
                ? primaryColor
                : (isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight),
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturedCards(BuildContext context, bool isDark, int recentCount, {bool isAdmin = false}) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
        // Universal AI Assistant
        _buildGradientActionCard(
          title: 'AI Assistant',
          subtitle: 'Ask any question with adaptive answers & evidence',
          icon: Icons.chat_bubble_outline_rounded,
          gradient: const LinearGradient(
            colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          key: const Key('action_ai_assistant'),
          onTap: () => context.push(RoutePaths.assistant),
        ),
        const SizedBox(width: 12),

        // Primary Card: Verify AI response
        _buildGradientActionCard(
          title: 'Verify AI response',
          subtitle: 'Corroborate LLM answers against web & scientific databases',
          icon: Icons.auto_awesome_rounded,
          gradient: const LinearGradient(
            colors: [Color(0xFF3B2A7A), Color(0xFF5B4AA8)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          badgeText: recentCount > 0 ? '$recentCount reports today' : null,
          key: const Key('action_verify_ai_response'),
          onTap: () => context.push(RoutePaths.verify),
        ),
        const SizedBox(width: 12),

        // Document verification
        _buildGradientActionCard(
          title: 'Verify Document',
          subtitle: 'PDF & DOCX paper extraction and citation checking',
          icon: Icons.description_outlined,
          gradient: const LinearGradient(
            colors: [Color(0xFF2A3D7A), Color(0xFF4A68B8)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          key: const Key('action_verify_document'),
          onTap: () => context.push(RoutePaths.documentUpload),
        ),
        const SizedBox(width: 12),

        // Screenshot analysis
        _buildGradientActionCard(
          title: 'Screenshot Fact-Check',
          subtitle: 'OCR and verify claims from social infographics',
          icon: Icons.image_search_outlined,
          gradient: const LinearGradient(
            colors: [Color(0xFF5B2A68), Color(0xFF8B429A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          key: const Key('action_verify_screenshot'),
          onTap: () => context.push(RoutePaths.ocrPreview),
        ),
        const SizedBox(width: 12),

        // Direct citation
        _buildGradientActionCard(
          title: 'Direct Citation (DOI/URL)',
          subtitle: 'Directly check claim consistency against source links',
          icon: Icons.menu_book_rounded,
          gradient: const LinearGradient(
            colors: [Color(0xFF1E5B54), Color(0xFF2E8E82)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          key: const Key('action_verify_citation'),
          onTap: () => context.push(RoutePaths.citationVerify),
        ),
        if (isAdmin) ...[
          const SizedBox(width: 12),
          _buildGradientActionCard(
            title: 'Admin Operations Console',
            subtitle: 'System performance, provider costs, and diagnostics',
            icon: Icons.admin_panel_settings_rounded,
            gradient: const LinearGradient(
              colors: [Color(0xFF7A4A2A), Color(0xFFB8784A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            key: const Key('action_admin_console'),
            onTap: () => context.push(RoutePaths.admin),
          ),
        ],
      ],
      ),
    );
  }

  Widget _buildGradientActionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required LinearGradient gradient,
    String? badgeText,
    Key? key,
    required VoidCallback onTap,
  }) {
    return Container(
      width: 250,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppTokens.radius20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2A000000),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(AppTokens.radius20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: Colors.white, size: 20),
                    ),
                    if (badgeText != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                        ),
                        child: Text(
                          badgeText,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 11,
                        height: 1.3,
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
  }

  Widget _buildStatTile({
    required String title,
    required num value,
    Color? valueColor,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: isDark ? AppTokens.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(AppTokens.radius14),
        border: Border.all(
          color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
        ),
        boxShadow: isDark ? AppTokens.elevationL1Dark : AppTokens.elevationL1Light,
      ),
      child: Column(
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
            ),
          ),
          const SizedBox(height: 4),
          AnimatedCounter(
            value: value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: valueColor ?? (isDark ? Colors.white : const Color(0xFF0F172A)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentItemTile(
    BuildContext context,
    VerificationDetail v,
    VerdictColors verdictColors,
    bool isDark,
  ) {
    final verdict = (v.verdict ?? 'UNSUPPORTED').toUpperCase();

    Color resultColor;
    IconData resultIcon;
    if (verdict == 'SUPPORTED') {
      resultColor = verdictColors.supported;
      resultIcon = Icons.check_circle_outline_rounded;
    } else if (verdict == 'CONTRADICTED') {
      resultColor = verdictColors.contradicted;
      resultIcon = Icons.cancel_outlined;
    } else {
      resultColor = verdictColors.unsupported;
      resultIcon = Icons.help_outline_rounded;
    }

    final dateStr = _formatDate(v.createdAt);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        key: Key('dashboard_recent_card_${v.id}'),
        decoration: BoxDecoration(
          color: isDark ? AppTokens.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(AppTokens.radius16),
          border: Border.all(
            color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
          ),
          boxShadow: isDark ? AppTokens.elevationL1Dark : AppTokens.elevationL1Light,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTokens.radius16),
            onTap: () {
              context.push(
                '${RoutePaths.verificationResult}/${v.id}',
                extra: v,
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  // Icon tile coloured by overall result
                  IconTile(
                    icon: resultIcon,
                    iconColor: resultColor,
                    backgroundColor: resultColor.withValues(alpha: 0.15),
                    size: 42,
                    iconSize: 20,
                  ),
                  const SizedBox(width: 12),
                  // Title, "N claims", coverage progress bar, date
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                v.title ?? v.text,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              dateStr,
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Text(
                              '${v.claimCount} claims',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value: (v.evidenceCoverage / 100.0).clamp(0.0, 1.0),
                                  minHeight: 4,
                                  backgroundColor: isDark ? const Color(0xFF1E2438) : const Color(0xFFEDEBF5),
                                  color: resultColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${v.evidenceCoverage.toInt()}%',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: resultColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
