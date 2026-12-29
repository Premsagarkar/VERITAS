import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/features/settings/presentation/providers/settings_provider.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';

abstract class VerificationCacheRepository {
  Future<void> cacheVerifications(List<VerificationDetail> items);
  List<VerificationDetail> getCachedVerifications();

  Future<void> cacheAnalytics(UserAnalytics analytics);
  UserAnalytics? getCachedAnalytics();

  Future<void> clearCache();
  Future<void> clear();
}

class VerificationCacheRepositoryImpl implements VerificationCacheRepository {
  static const String _verificationsKey = 'veritas_cached_verifications_v1';
  static const String _analyticsKey = 'veritas_cached_analytics_v1';

  final SharedPreferences _prefs;

  VerificationCacheRepositoryImpl(this._prefs);

  @override
  Future<void> cacheVerifications(List<VerificationDetail> items) async {
    try {
      final jsonList = items.map((e) => e.toJson()).toList();
      final jsonString = jsonEncode(jsonList);
      await _prefs.setString(_verificationsKey, jsonString);
    } catch (_) {
      // Ignore cache persistence errors
    }
  }

  @override
  List<VerificationDetail> getCachedVerifications() {
    try {
      final raw = _prefs.getString(_verificationsKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => VerificationDetail.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> cacheAnalytics(UserAnalytics analytics) async {
    try {
      final jsonString = jsonEncode(analytics.toJson());
      await _prefs.setString(_analyticsKey, jsonString);
    } catch (_) {
      // Ignore cache persistence errors
    }
  }

  @override
  UserAnalytics? getCachedAnalytics() {
    try {
      final raw = _prefs.getString(_analyticsKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return UserAnalytics.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> clearCache() async {
    await _prefs.remove(_verificationsKey);
    await _prefs.remove(_analyticsKey);
  }

  @override
  Future<void> clear() => clearCache();
}

final verificationCacheRepositoryProvider = Provider<VerificationCacheRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return VerificationCacheRepositoryImpl(prefs);
});
