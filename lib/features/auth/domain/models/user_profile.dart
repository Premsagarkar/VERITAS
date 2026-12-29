import 'package:flutter/foundation.dart';

@immutable
class NotificationSettings {
  final bool email;
  final bool push;
  final bool jobCompleted;

  const NotificationSettings({
    this.email = true,
    this.push = true,
    this.jobCompleted = true,
  });

  NotificationSettings copyWith({
    bool? email,
    bool? push,
    bool? jobCompleted,
  }) {
    return NotificationSettings(
      email: email ?? this.email,
      push: push ?? this.push,
      jobCompleted: jobCompleted ?? this.jobCompleted,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'push': push,
      'jobCompleted': jobCompleted,
    };
  }

  factory NotificationSettings.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const NotificationSettings();
    return NotificationSettings(
      email: map['email'] as bool? ?? true,
      push: map['push'] as bool? ?? true,
      jobCompleted: map['jobCompleted'] as bool? ?? true,
    );
  }
}

@immutable
class VerificationStats {
  final int totalVerifications;
  final int supportedCount;
  final int contradictedCount;
  final int unsupportedCount;

  const VerificationStats({
    this.totalVerifications = 0,
    this.supportedCount = 0,
    this.contradictedCount = 0,
    this.unsupportedCount = 0,
  });

  VerificationStats copyWith({
    int? totalVerifications,
    int? supportedCount,
    int? contradictedCount,
    int? unsupportedCount,
  }) {
    return VerificationStats(
      totalVerifications: totalVerifications ?? this.totalVerifications,
      supportedCount: supportedCount ?? this.supportedCount,
      contradictedCount: contradictedCount ?? this.contradictedCount,
      unsupportedCount: unsupportedCount ?? this.unsupportedCount,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'totalVerifications': totalVerifications,
      'supportedCount': supportedCount,
      'contradictedCount': contradictedCount,
      'unsupportedCount': unsupportedCount,
    };
  }

  factory VerificationStats.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const VerificationStats();
    return VerificationStats(
      totalVerifications: (map['totalVerifications'] as num?)?.toInt() ?? 0,
      supportedCount: (map['supportedCount'] as num?)?.toInt() ?? 0,
      contradictedCount: (map['contradictedCount'] as num?)?.toInt() ?? 0,
      unsupportedCount: (map['unsupportedCount'] as num?)?.toInt() ?? 0,
    );
  }
}

@immutable
class UserProfile {
  final String userId;
  final String name;
  final String email;
  final String? photo;
  final String createdAt;
  final String lastLogin;
  final Map<String, dynamic> preferences;
  final String theme;
  final NotificationSettings notificationSettings;
  final VerificationStats stats;
  final bool isAdmin;

  const UserProfile({
    required this.userId,
    required this.name,
    required this.email,
    this.photo,
    required this.createdAt,
    required this.lastLogin,
    this.preferences = const {},
    this.theme = 'system',
    this.notificationSettings = const NotificationSettings(),
    this.stats = const VerificationStats(),
    this.isAdmin = false,
  });

  UserProfile copyWith({
    String? userId,
    String? name,
    String? email,
    String? photo,
    String? createdAt,
    String? lastLogin,
    Map<String, dynamic>? preferences,
    String? theme,
    NotificationSettings? notificationSettings,
    VerificationStats? stats,
    bool? isAdmin,
  }) {
    return UserProfile(
      userId: userId ?? this.userId,
      name: name ?? this.name,
      email: email ?? this.email,
      photo: photo ?? this.photo,
      createdAt: createdAt ?? this.createdAt,
      lastLogin: lastLogin ?? this.lastLogin,
      preferences: preferences ?? this.preferences,
      theme: theme ?? this.theme,
      notificationSettings: notificationSettings ?? this.notificationSettings,
      stats: stats ?? this.stats,
      isAdmin: isAdmin ?? this.isAdmin,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'name': name,
      'email': email,
      'photo': photo,
      'createdAt': createdAt,
      'lastLogin': lastLogin,
      'preferences': preferences,
      'theme': theme,
      'notificationSettings': notificationSettings.toMap(),
      'stats': stats.toMap(),
      'isAdmin': isAdmin,
    };
  }

  static String _parseDateTimeString(dynamic value) {
    if (value is String) return value;
    if (value != null) {
      try {
        final dynamic dyn = value;
        if (dyn.toDate != null) {
          return (dyn.toDate() as DateTime).toIso8601String();
        }
      } catch (_) {}
      return value.toString();
    }
    return DateTime.now().toIso8601String();
  }

  factory UserProfile.fromMap(Map<String, dynamic> map, String id) {
    return UserProfile(
      userId: id,
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
      photo: map['photo'] as String?,
      createdAt: _parseDateTimeString(map['createdAt']),
      lastLogin: _parseDateTimeString(map['lastLogin']),
      preferences: (map['preferences'] as Map<String, dynamic>?) ?? {},
      theme: map['theme'] as String? ?? 'system',
      notificationSettings: NotificationSettings.fromMap(
        map['notificationSettings'] as Map<String, dynamic>?,
      ),
      stats: VerificationStats.fromMap(
        map['stats'] as Map<String, dynamic>?,
      ),
      isAdmin: (map['isAdmin'] as bool?) ?? (map['admin'] as bool?) ?? false,
    );
  }
}
