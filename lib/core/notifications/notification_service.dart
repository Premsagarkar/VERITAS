import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';

class NotificationSettings {
  final bool pushEnabled;
  final bool jobCompletionAlerts;
  final bool jobFailureAlerts;
  final bool permissionGranted;

  const NotificationSettings({
    this.pushEnabled = true,
    this.jobCompletionAlerts = true,
    this.jobFailureAlerts = true,
    this.permissionGranted = true,
  });

  NotificationSettings copyWith({
    bool? pushEnabled,
    bool? jobCompletionAlerts,
    bool? jobFailureAlerts,
    bool? permissionGranted,
  }) {
    return NotificationSettings(
      pushEnabled: pushEnabled ?? this.pushEnabled,
      jobCompletionAlerts: jobCompletionAlerts ?? this.jobCompletionAlerts,
      jobFailureAlerts: jobFailureAlerts ?? this.jobFailureAlerts,
      permissionGranted: permissionGranted ?? this.permissionGranted,
    );
  }
}

class NotificationService extends StateNotifier<NotificationSettings> {
  final Ref _ref;
  static const channelId = 'veritas_job_notifications';
  static const channelName = 'VERITAS Job Updates';

  NotificationService(this._ref) : super(const NotificationSettings()) {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      state = NotificationSettings(
        pushEnabled: prefs.getBool('notif_push_enabled') ?? true,
        jobCompletionAlerts: prefs.getBool('notif_job_completion') ?? true,
        jobFailureAlerts: prefs.getBool('notif_job_failure') ?? true,
        permissionGranted: prefs.getBool('notif_perm_granted') ?? true,
      );
    } catch (_) {}
  }

  Future<bool> requestNotificationPermission() async {
    try {
      // Set granted and persist
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('notif_perm_granted', true);
      state = state.copyWith(permissionGranted: true);

      // Register device token with backend
      final repo = _ref.read(verificationRepositoryProvider);
      await repo.registerNotificationToken('fcm_token_${DateTime.now().millisecondsSinceEpoch}');
      return true;
    } catch (e) {
      debugPrint('Error requesting notification permission: $e');
      return false;
    }
  }

  Future<void> setPushEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notif_push_enabled', enabled);
    state = state.copyWith(pushEnabled: enabled);
  }

  Future<void> setJobCompletionAlerts(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notif_job_completion', enabled);
    state = state.copyWith(jobCompletionAlerts: enabled);
  }

  Future<void> setJobFailureAlerts(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notif_job_failure', enabled);
    state = state.copyWith(jobFailureAlerts: enabled);
  }

  Future<bool> sendTestNotification() async {
    try {
      final repo = _ref.read(verificationRepositoryProvider);
      return await repo.sendTestNotification();
    } catch (e) {
      debugPrint('Failed to send test notification: $e');
      return false;
    }
  }
}

final notificationServiceProvider =
    StateNotifierProvider<NotificationService, NotificationSettings>((ref) {
  return NotificationService(ref);
});
