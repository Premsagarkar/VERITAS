import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/core/theme/theme_extensions.dart';
import 'package:veritas/features/settings/domain/models/settings_models.dart';

class SettingsRepository {
  final SharedPreferences _prefs;

  SettingsRepository(this._prefs);

  static const String keyAccentColor = 'settings_accent_color';
  static const String keyTextScale = 'settings_text_scale';
  static const String keyShapeStyle = 'settings_shape_style';
  static const String keyLanguageCode = 'settings_language_code';

  static const String keyNotifPush = 'notif_push_enabled';
  static const String keyNotifCompleted = 'notif_verification_completed';
  static const String keyNotifFailed = 'notif_verification_failed';
  static const String keyNotifDocument = 'notif_document_processing';
  static const String keyNotifSounds = 'notif_sounds_vibration';

  FirebaseAuth? get _auth {
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  FirebaseFirestore? get _firestore {
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  ThemeMode getThemeMode() {
    final themeString = _prefs.getString(AppConstants.keyThemeMode);
    switch (themeString) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    String modeString;
    switch (mode) {
      case ThemeMode.light:
        modeString = 'light';
        break;
      case ThemeMode.dark:
        modeString = 'dark';
        break;
      case ThemeMode.system:
        modeString = 'system';
        break;
    }
    await _prefs.setString(AppConstants.keyThemeMode, modeString);
    await _syncPreferencesToFirestore();
  }

  AppSettings getSettings() {
    final themeMode = getThemeMode();
    final accentId = _prefs.getString(keyAccentColor) ?? AppAccentColor.violet.id;
    final accentColor = AppAccentColor.fromId(accentId);
    final textScale = _prefs.getDouble(keyTextScale) ?? 1.0;

    final shapeStr = _prefs.getString(keyShapeStyle);
    final shapeStyle = shapeStr == 'crisp'
        ? ShapeStyle.crisp
        : (shapeStr == 'soft' ? ShapeStyle.soft : ShapeStyle.rounded);

    final languageCode = _prefs.getString(keyLanguageCode) ?? 'en';

    final notifications = AppNotificationPreferences(
      pushEnabled: _prefs.getBool(keyNotifPush) ?? true,
      verificationCompleted: _prefs.getBool(keyNotifCompleted) ?? true,
      verificationFailed: _prefs.getBool(keyNotifFailed) ?? true,
      documentProcessing: _prefs.getBool(keyNotifDocument) ?? true,
      soundsAndVibration: _prefs.getBool(keyNotifSounds) ?? true,
    );

    return AppSettings(
      themeMode: themeMode,
      accentColor: accentColor,
      textScale: textScale,
      shapeStyle: shapeStyle,
      languageCode: languageCode,
      notifications: notifications,
    );
  }

  Future<void> saveSettings(AppSettings settings) async {
    // 1. Theme Mode
    String modeString;
    switch (settings.themeMode) {
      case ThemeMode.light:
        modeString = 'light';
        break;
      case ThemeMode.dark:
        modeString = 'dark';
        break;
      case ThemeMode.system:
        modeString = 'system';
        break;
    }
    await _prefs.setString(AppConstants.keyThemeMode, modeString);

    // 2. Personalization
    await _prefs.setString(keyAccentColor, settings.accentColor.id);
    await _prefs.setDouble(keyTextScale, settings.textScale);
    await _prefs.setString(keyShapeStyle, settings.shapeStyle.name);
    await _prefs.setString(keyLanguageCode, settings.languageCode);

    // 3. Notifications
    await _prefs.setBool(keyNotifPush, settings.notifications.pushEnabled);
    await _prefs.setBool(keyNotifCompleted, settings.notifications.verificationCompleted);
    await _prefs.setBool(keyNotifFailed, settings.notifications.verificationFailed);
    await _prefs.setBool(keyNotifDocument, settings.notifications.documentProcessing);
    await _prefs.setBool(keyNotifSounds, settings.notifications.soundsAndVibration);

    // 4. Firestore Sync
    await _syncPreferencesToFirestore(settings);
  }

  Future<void> _syncPreferencesToFirestore([AppSettings? currentSettings]) async {
    try {
      final user = _auth?.currentUser;
      final firestore = _firestore;
      if (user != null && firestore != null) {
        final settings = currentSettings ?? getSettings();
        await firestore.collection('users').doc(user.uid).set({
          'preferences': settings.toPreferencesMap(),
          'notificationSettings': settings.notifications.toFirestoreMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('Firestore preferences sync skipped or failed: $e');
    }
  }

  bool isOnboardingCompleted() {
    return _prefs.getBool(AppConstants.keyOnboardingCompleted) ?? false;
  }

  Future<void> setOnboardingCompleted(bool completed) async {
    await _prefs.setBool(AppConstants.keyOnboardingCompleted, completed);
  }

  Future<void> clearAll() async {
    await _prefs.clear();
  }
}
