import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/core/network/dio_client.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/features/settings/presentation/providers/settings_draft_provider.dart';
import 'package:veritas/features/settings/presentation/providers/settings_provider.dart';
import 'package:veritas/features/settings/presentation/widgets/ghost_theme_toggle.dart';
import 'package:veritas/features/settings/presentation/widgets/pending_changes_bar.dart';
import 'package:veritas/features/settings/presentation/widgets/settings_row_tile.dart';
import 'package:veritas/l10n/app_localizations.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/depth_card.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draftState = ref.watch(settingsDraftProvider);
    final draft = draftState.draft;
    final user = ref.watch(currentUserProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return RepaintBoundary(
      key: ghostRepaintBoundaryKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.settings),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(RoutePaths.dashboard);
              }
            },
          ),
        ),
        bottomNavigationBar: const PendingChangesBar(),
        body: Stack(
          children: [
            const Positioned.fill(child: AppBackground()),
            ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              children: [
                // 1. TOP HERO CARD WITH LIGHT/DARK TOGGLE
                DepthCard(
                  padding: const EdgeInsets.all(18),
                  borderRadius: AppTokens.radius20,
                  enableTilt: false,
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1E1A38)
                              : const Color(0xFFECE8F7),
                          borderRadius: BorderRadius.circular(AppTokens.radius14),
                        ),
                        child: Center(
                          child: Icon(
                            isDark ? Icons.nightlight_round : Icons.wb_sunny_rounded,
                            color: isDark ? const Color(0xFF9B86F0) : const Color(0xFFF59E0B),
                            size: 26,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isDark ? 'Dark mode / Tap to go light' : 'Light mode / Tap to go dark',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Dark Theme',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GhostThemeToggle(
                        toggleKey: const Key('theme_dark_radio'),
                        isDark: isDark,
                        onToggle: (newIsDark) {
                          final newMode = newIsDark ? ThemeMode.dark : ThemeMode.light;
                          ref.read(settingsDraftProvider.notifier).applyImmediateThemeMode(newMode);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // SECTION 1: PERSONALIZATION
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    l10n.personalization,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: colors.primary,
                    ),
                  ),
                ),
                DepthCard(
                  padding: EdgeInsets.zero,
                  borderRadius: AppTokens.radius18,
                  enableTilt: false,
                  child: Column(
                    children: [
                      SettingsRowTile(
                        tileKey: const Key('settings_appearance_tile'),
                        index: 0,
                        icon: Icons.palette_outlined,
                        iconColor: draft.accentColor.color,
                        title: l10n.appearance,
                        summary: draft.appearanceSummary,
                        onTap: () => context.push(RoutePaths.settingsAppearance),
                      ),
                      const Divider(height: 1),
                      SettingsRowTile(
                        tileKey: const Key('settings_language_tile'),
                        index: 1,
                        icon: Icons.language_rounded,
                        title: l10n.language,
                        summary: draft.languageName,
                        onTap: () => context.push(RoutePaths.settingsLanguage),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // SECTION 2: ALERTS
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    l10n.alerts,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: colors.primary,
                    ),
                  ),
                ),
                DepthCard(
                  padding: EdgeInsets.zero,
                  borderRadius: AppTokens.radius18,
                  enableTilt: false,
                  child: SettingsRowTile(
                    tileKey: const Key('settings_notifications_tile'),
                    index: 2,
                    icon: Icons.notifications_none_rounded,
                    title: l10n.notifications,
                    summary: draft.notificationsSummary,
                    onTap: () => context.push(RoutePaths.settingsNotifications),
                  ),
                ),
                const SizedBox(height: 24),

                // SECTION 3: PRIVACY & SECURITY
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    l10n.privacyAndSecurity,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: colors.primary,
                    ),
                  ),
                ),
                DepthCard(
                  padding: EdgeInsets.zero,
                  borderRadius: AppTokens.radius18,
                  enableTilt: false,
                  child: Column(
                    children: [
                      SettingsRowTile(
                        tileKey: const Key('settings_privacy_tile'),
                        index: 3,
                        icon: Icons.privacy_tip_outlined,
                        title: l10n.privacy,
                        summary: 'Export data \u00b7 Clear cache \u00b7 GDPR purge',
                        onTap: () => context.push(RoutePaths.settingsPrivacy),
                      ),
                      const Divider(height: 1),
                      SettingsRowTile(
                        tileKey: const Key('settings_security_tile'),
                        index: 4,
                        icon: Icons.shield_outlined,
                        title: l10n.security,
                        summary: user != null
                            ? '${user.email} \u00b7 ${user.isEmailVerified ? "Verified" : "Unverified"}'
                            : 'Credentials, password & session',
                        onTap: () => context.push(RoutePaths.settingsSecurity),
                      ),
                      const Divider(height: 1),
                      SettingsRowTile(
                        tileKey: const Key('settings_backend_url_tile'),
                        index: 5,
                        icon: Icons.dns_outlined,
                        title: 'Backend Server URL',
                        summary: AppConstants.baseUrl,
                        onTap: () => _showBackendUrlDialog(context, ref),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showBackendUrlDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: AppConstants.baseUrl);
    String? healthStatus;
    bool testing = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Backend Server URL'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Use http://127.0.0.1:8000 for USB (adb reverse) or http://<PC-LAN-IP>:8000 on Wi-Fi.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'API Base URL',
                  hintText: 'http://127.0.0.1:8000',
                  border: OutlineInputBorder(),
                ),
              ),
              if (healthStatus != null) ...[
                const SizedBox(height: 10),
                Text(
                  healthStatus!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: healthStatus!.startsWith('Connected') ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: testing
                  ? null
                  : () async {
                      setState(() {
                        testing = true;
                        healthStatus = 'Checking /health...';
                      });
                      final prefs = ref.read(sharedPreferencesProvider);
                      await AppConstants.setCustomApiBaseUrl(prefs, controller.text);
                      final ok = await ref.read(dioClientProvider).checkHealth();
                      setState(() {
                        testing = false;
                        healthStatus = ok
                            ? 'Connected: ${AppConstants.baseUrl}/health'
                            : 'Failed to reach ${AppConstants.baseUrl}/health';
                      });
                    },
              child: const Text('Test Health'),
            ),
            TextButton(
              onPressed: () async {
                final prefs = ref.read(sharedPreferencesProvider);
                await AppConstants.setCustomApiBaseUrl(prefs, controller.text);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
