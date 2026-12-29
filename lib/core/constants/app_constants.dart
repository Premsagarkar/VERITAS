import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppConstants {
  static const String appName = 'VERITAS';
  static const String appTagline = 'Evidence you can verify';
  static const String appVersion = '1.0.0';

  // Storage Keys
  static const String keyThemeMode = 'veritas_theme_mode';
  static const String keyOnboardingCompleted = 'veritas_onboarding_completed';
  static const String keyAuthToken = 'veritas_auth_token';
  static const String keyUserId = 'veritas_user_id';
  static const String keyUserEmail = 'veritas_user_email';
  static const String keyApiBaseUrl = 'veritas_api_base_url';

  // API Base URLs
  static const String _envApiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static String? _customApiBaseUrl;

  static void initFromPrefs(SharedPreferences prefs) {
    final saved = prefs.getString(keyApiBaseUrl)?.trim();
    if (saved != null && saved.isNotEmpty) {
      _customApiBaseUrl = saved;
    }
  }

  static Future<void> setCustomApiBaseUrl(SharedPreferences prefs, String? url) async {
    final clean = url?.trim();
    if (clean == null || clean.isEmpty) {
      _customApiBaseUrl = null;
      await prefs.remove(keyApiBaseUrl);
    } else {
      _customApiBaseUrl = clean.endsWith('/') ? clean.substring(0, clean.length - 1) : clean;
      await prefs.setString(keyApiBaseUrl, _customApiBaseUrl!);
    }
  }

  static String get apiBaseUrl {
    if (_customApiBaseUrl != null && _customApiBaseUrl!.isNotEmpty) {
      return _customApiBaseUrl!;
    }
    if (_envApiBaseUrl.isNotEmpty) {
      final clean = _envApiBaseUrl.trim();
      return clean.endsWith('/') ? clean.substring(0, clean.length - 1) : clean;
    }
    if (kReleaseMode) {
      // Never silently fall back to emulator localhost in release builds
      return '';
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  static bool get hasConfiguredApiUrl => apiBaseUrl.isNotEmpty;
  static bool get isHttpsConfigured => apiBaseUrl.toLowerCase().startsWith('https://');

  static String get defaultApiBaseUrl => apiBaseUrl;
  static String get baseUrl => apiBaseUrl;
}
