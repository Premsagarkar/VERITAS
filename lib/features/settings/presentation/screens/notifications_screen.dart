import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/core/notifications/notification_service.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/features/settings/presentation/providers/settings_draft_provider.dart';
import 'package:veritas/features/settings/presentation/widgets/pending_changes_bar.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/depth_card.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _isSendingTest = false;
  bool _osPermissionGranted = true;

  @override
  void initState() {
    super.initState();
    _checkOsPermission();
  }

  void _checkOsPermission() {
    final notifService = ref.read(notificationServiceProvider);
    setState(() {
      _osPermissionGranted = notifService.permissionGranted;
    });
  }

  Future<void> _requestOsPermission() async {
    final granted = await ref.read(notificationServiceProvider.notifier).requestNotificationPermission();
    setState(() => _osPermissionGranted = granted);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            granted
                ? 'Notification permissions enabled!'
                : 'Permission was denied. Please enable in device settings.',
          ),
        ),
      );
    }
  }

  Future<void> _sendTestNotification() async {
    setState(() => _isSendingTest = true);
    try {
      final success = await ref.read(notificationServiceProvider.notifier).sendTestNotification();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? 'Test notification dispatched to system tray!'
                  : 'Could not send test notification. Check network and FCM token registration.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSendingTest = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draftState = ref.watch(settingsDraftProvider);
    final notifs = draftState.draft.notifications;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
      ),
      bottomNavigationBar: const PendingChangesBar(),
      body: Stack(
        children: [
          const Positioned.fill(child: AppBackground()),
          ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            children: [
              // 1. PREVIEW NOTIFICATION CARD AT TOP
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'NOTIFICATION BANNER PREVIEW',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: AppTokens.textSecondaryDark,
                  ),
                ),
              ),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: notifs.pushEnabled ? 1.0 : 0.45,
                child: DepthCard(
                  padding: const EdgeInsets.all(16),
                  borderRadius: AppTokens.radius18,
                  enableTilt: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: colors.primary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.shield_outlined, color: Colors.white, size: 14),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'VERITAS',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'Just now',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Your verification report is ready',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Claim analysis completed with 94% corroboration. Tap to review findings.',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 2. OS PERMISSION FLOW (Android 13+)
              if (!_osPermissionGranted) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(AppTokens.radius14),
                    border: Border.all(color: Colors.amber.withValues(alpha: 0.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 20),
                          SizedBox(width: 8),
                          Text(
                            'System Notifications Disabled',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Android 13+ requires explicit OS permission to post alerts. Enable notifications to receive verification completions in the background.',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        key: const Key('request_notification_permission_button'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber.shade700,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 36),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: _requestOsPermission,
                        child: const Text('Grant Notification Permission', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],

              // 3. MASTER TOGGLE
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'MASTER PREFERENCE',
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
                child: SwitchListTile(
                  key: const Key('notification_push_master_switch'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  activeThumbColor: colors.primary,
                  secondary: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.notifications_active_outlined, color: colors.primary, size: 20),
                  ),
                  title: const Text('Push Notifications', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  subtitle: const Text('Allow VERITAS to send push alerts to this device', style: TextStyle(fontSize: 12)),
                  value: notifs.pushEnabled,
                  onChanged: (val) {
                    HapticFeedback.lightImpact();
                    ref.read(settingsDraftProvider.notifier).updateDraftNotifications(
                          notifs.copyWith(pushEnabled: val),
                        );
                  },
                ),
              ),
              const SizedBox(height: 20),

              // 4. GRANULAR ALERT CATEGORIES
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'ALERT CATEGORIES',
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
                    SwitchListTile(
                      key: const Key('notification_completed_switch'),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                      activeThumbColor: colors.primary,
                      secondary: const Icon(Icons.check_circle_outline_rounded, color: AppTokens.verdictGreen),
                      title: const Text('Verification Completed', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: const Text('Alert when evidence analysis finishes successfully', style: TextStyle(fontSize: 12)),
                      value: notifs.verificationCompleted,
                      onChanged: notifs.pushEnabled
                          ? (val) {
                              HapticFeedback.lightImpact();
                              ref.read(settingsDraftProvider.notifier).updateDraftNotifications(
                                    notifs.copyWith(verificationCompleted: val),
                                  );
                            }
                          : null,
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      key: const Key('notification_failed_switch'),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                      activeThumbColor: colors.primary,
                      secondary: const Icon(Icons.error_outline_rounded, color: AppTokens.verdictRed),
                      title: const Text('Verification Failed', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: const Text('Alert if analysis encountered unresolvable errors', style: TextStyle(fontSize: 12)),
                      value: notifs.verificationFailed,
                      onChanged: notifs.pushEnabled
                          ? (val) {
                              HapticFeedback.lightImpact();
                              ref.read(settingsDraftProvider.notifier).updateDraftNotifications(
                                    notifs.copyWith(verificationFailed: val),
                                  );
                            }
                          : null,
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      key: const Key('notification_document_switch'),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                      activeThumbColor: colors.primary,
                      secondary: Icon(Icons.description_outlined, color: colors.primary),
                      title: const Text('Document Processing', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: const Text('Alert when OCR and file extraction complete', style: TextStyle(fontSize: 12)),
                      value: notifs.documentProcessing,
                      onChanged: notifs.pushEnabled
                          ? (val) {
                              HapticFeedback.lightImpact();
                              ref.read(settingsDraftProvider.notifier).updateDraftNotifications(
                                    notifs.copyWith(documentProcessing: val),
                                  );
                            }
                          : null,
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      key: const Key('notification_sounds_switch'),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                      activeThumbColor: colors.primary,
                      secondary: Icon(Icons.volume_up_outlined, color: colors.primary),
                      title: const Text('Sounds & Vibration', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: const Text('Play sound and vibrate on alert delivery', style: TextStyle(fontSize: 12)),
                      value: notifs.soundsAndVibration,
                      onChanged: notifs.pushEnabled
                          ? (val) {
                              HapticFeedback.lightImpact();
                              ref.read(settingsDraftProvider.notifier).updateDraftNotifications(
                                    notifs.copyWith(soundsAndVibration: val),
                                  );
                            }
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 5. TEST NOTIFICATION TRIGGER
              DepthCard(
                padding: EdgeInsets.zero,
                borderRadius: AppTokens.radius18,
                enableTilt: false,
                child: ListTile(
                  key: const Key('settings_send_test_notification'),
                  leading: Icon(Icons.send_rounded, color: colors.primary),
                  title: const Text('Send Test Push Notification', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Verify local notification sound and system dispatch', style: TextStyle(fontSize: 12)),
                  trailing: _isSendingTest
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                  onTap: _isSendingTest ? null : _sendTestNotification,
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ],
      ),
    );
  }
}
