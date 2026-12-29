import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/features/verification/data/verification_cache_repository.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/depth_card.dart';

class PrivacyScreen extends ConsumerStatefulWidget {
  const PrivacyScreen({super.key});

  @override
  ConsumerState<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends ConsumerState<PrivacyScreen> {
  bool _isExporting = false;
  bool _isDeleting = false;

  Future<void> _exportData() async {
    setState(() => _isExporting = true);
    try {
      final repo = ref.read(verificationRepositoryProvider);
      final data = await repo.exportMyData();
      final jsonString = const JsonEncoder.withIndent('  ').convert(data);

      await Share.share(
        jsonString,
        subject: 'VERITAS_UserData_Export_${DateTime.now().millisecondsSinceEpoch}.json',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to export data: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _clearLocalCache() async {
    try {
      final cacheRepo = ref.read(verificationCacheRepositoryProvider);
      await cacheRepo.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Offline report cache cleared successfully.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to clear cache: $e')),
        );
      }
    }
  }

  Future<void> _showDeleteAccountDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radius20)),
        title: const Text('Delete Account & Purge Data?'),
        content: const Text(
          'This action is irreversible. All your verifications, claim history, saved reports, and profile records will be permanently deleted from VERITAS servers in accordance with GDPR compliance.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            key: const Key('confirm_delete_account_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTokens.verdictRed,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radius12)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete Permanently', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() => _isDeleting = true);
      try {
        final repo = ref.read(verificationRepositoryProvider);
        await repo.deleteAccountAndPurgeData();
        await ref.read(verificationCacheRepositoryProvider).clear();
        await ref.read(authNotifierProvider.notifier).signOut();
        if (mounted) {
          context.go(RoutePaths.login);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete account: $e')),
          );
        }
      } finally {
        if (mounted) setState(() => _isDeleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy & Data'),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: AppBackground()),
          ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            children: [
              // GDPR Explanation Banner
              DepthCard(
                padding: const EdgeInsets.all(16),
                borderRadius: AppTokens.radius18,
                enableTilt: false,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.privacy_tip_outlined, color: colors.primary, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Your Data, Your Ownership',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'VERITAS complies with GDPR & CCPA privacy standards. You can download an export or purge your records at any time.',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Data Actions
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'DATA CONTROLS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: AppTokens.textSecondaryDark,
                  ),
                ),
              ),
              DepthCard(
                padding: EdgeInsets.zero,
                borderRadius: AppTokens.radius18,
                enableTilt: false,
                child: Column(
                  children: [
                    ListTile(
                      key: const Key('settings_export_data_tile'),
                      leading: Icon(Icons.download_rounded, color: colors.primary),
                      title: const Text('Export My Data', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Download complete JSON archive of your verifications & jobs', style: TextStyle(fontSize: 12)),
                      trailing: _isExporting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                      onTap: _isExporting ? null : _exportData,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('settings_clear_cache_tile'),
                      leading: Icon(Icons.cached_rounded, color: colors.primary),
                      title: const Text('Clear Local Cache', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Purge locally cached reports and claim offline storage', style: TextStyle(fontSize: 12)),
                      onTap: _clearLocalCache,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Danger Zone
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'DANGER ZONE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: AppTokens.verdictRed,
                  ),
                ),
              ),
              DepthCard(
                padding: EdgeInsets.zero,
                borderRadius: AppTokens.radius18,
                enableTilt: false,
                child: ListTile(
                  key: const Key('settings_delete_account_tile'),
                  leading: const Icon(Icons.delete_forever_rounded, color: AppTokens.verdictRed),
                  title: const Text(
                    'Delete Account & Purge Data',
                    style: TextStyle(color: AppTokens.verdictRed, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('Permanently wipe all verifications, jobs, and user records', style: TextStyle(fontSize: 12)),
                  trailing: _isDeleting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppTokens.verdictRed),
                  onTap: _isDeleting ? null : _showDeleteAccountDialog,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
