import 'package:flutter/material.dart';
import 'package:veritas/core/theme/theme_extensions.dart';

enum AppAccentColor {
  violet(
    id: 'violet',
    name: 'Violet',
    color: Color(0xFF5B3FA6),
    lightColor: Color(0xFF9B86F0),
    darkColor: Color(0xFF2E1F63),
    gradient: LinearGradient(
      colors: [Color(0xFF3B2A7A), Color(0xFF5B4AA8)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  ),
  blue(
    id: 'blue',
    name: 'Blue',
    color: Color(0xFF2563EB),
    lightColor: Color(0xFF60A5FA),
    darkColor: Color(0xFF1E40AF),
    gradient: LinearGradient(
      colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  ),
  pink(
    id: 'pink',
    name: 'Pink',
    color: Color(0xFFDB2777),
    lightColor: Color(0xFFF472B6),
    darkColor: Color(0xFF9D174D),
    gradient: LinearGradient(
      colors: [Color(0xFF831843), Color(0xFFDB2777)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  ),
  green(
    id: 'green',
    name: 'Green',
    color: Color(0xFF16A34A),
    lightColor: Color(0xFF4ADE80),
    darkColor: Color(0xFF166534),
    gradient: LinearGradient(
      colors: [Color(0xFF14532D), Color(0xFF16A34A)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  ),
  orange(
    id: 'orange',
    name: 'Orange',
    color: Color(0xFFEA580C),
    lightColor: Color(0xFFFB923C),
    darkColor: Color(0xFF9A3412),
    gradient: LinearGradient(
      colors: [Color(0xFF7C2D12), Color(0xFFEA580C)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  final String id;
  final String name;
  final Color color;
  final Color lightColor;
  final Color darkColor;
  final LinearGradient gradient;

  const AppAccentColor({
    required this.id,
    required this.name,
    required this.color,
    required this.lightColor,
    required this.darkColor,
    required this.gradient,
  });

  static AppAccentColor fromId(String? id) {
    return AppAccentColor.values.firstWhere(
      (e) => e.id == id,
      orElse: () => AppAccentColor.violet,
    );
  }
}

class TextScalePreset {
  final double scale;
  final String label;

  const TextScalePreset(this.scale, this.label);

  static const List<TextScalePreset> presets = [
    TextScalePreset(0.9, 'Small'),
    TextScalePreset(1.0, 'Default'),
    TextScalePreset(1.15, 'Large'),
    TextScalePreset(1.3, 'Extra large'),
  ];

  static String getLabelForScale(double scale) {
    for (final p in presets) {
      if ((p.scale - scale).abs() < 0.05) return p.label;
    }
    return '${(scale * 100).round()}%';
  }
}

class AppNotificationPreferences {
  final bool pushEnabled;
  final bool verificationCompleted;
  final bool verificationFailed;
  final bool documentProcessing;
  final bool soundsAndVibration;

  const AppNotificationPreferences({
    this.pushEnabled = true,
    this.verificationCompleted = true,
    this.verificationFailed = true,
    this.documentProcessing = true,
    this.soundsAndVibration = true,
  });

  AppNotificationPreferences copyWith({
    bool? pushEnabled,
    bool? verificationCompleted,
    bool? verificationFailed,
    bool? documentProcessing,
    bool? soundsAndVibration,
  }) {
    return AppNotificationPreferences(
      pushEnabled: pushEnabled ?? this.pushEnabled,
      verificationCompleted: verificationCompleted ?? this.verificationCompleted,
      verificationFailed: verificationFailed ?? this.verificationFailed,
      documentProcessing: documentProcessing ?? this.documentProcessing,
      soundsAndVibration: soundsAndVibration ?? this.soundsAndVibration,
    );
  }

  Map<String, dynamic> toFirestoreMap() {
    return {
      'pushEnabled': pushEnabled,
      'verificationCompleted': verificationCompleted,
      'verificationFailed': verificationFailed,
      'documentProcessing': documentProcessing,
      'soundsAndVibration': soundsAndVibration,
    };
  }

  factory AppNotificationPreferences.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const AppNotificationPreferences();
    return AppNotificationPreferences(
      pushEnabled: map['pushEnabled'] as bool? ?? true,
      verificationCompleted: map['verificationCompleted'] as bool? ?? true,
      verificationFailed: map['verificationFailed'] as bool? ?? true,
      documentProcessing: map['documentProcessing'] as bool? ?? true,
      soundsAndVibration: map['soundsAndVibration'] as bool? ?? true,
    );
  }
}

class AppSettings {
  final ThemeMode themeMode;
  final AppAccentColor accentColor;
  final double textScale;
  final ShapeStyle shapeStyle;
  final String languageCode;
  final AppNotificationPreferences notifications;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.accentColor = AppAccentColor.violet,
    this.textScale = 1.0,
    this.shapeStyle = ShapeStyle.rounded,
    this.languageCode = 'en',
    this.notifications = const AppNotificationPreferences(),
  });

  AppSettings copyWith({
    ThemeMode? themeMode,
    AppAccentColor? accentColor,
    double? textScale,
    ShapeStyle? shapeStyle,
    String? languageCode,
    AppNotificationPreferences? notifications,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      accentColor: accentColor ?? this.accentColor,
      textScale: textScale ?? this.textScale,
      shapeStyle: shapeStyle ?? this.shapeStyle,
      languageCode: languageCode ?? this.languageCode,
      notifications: notifications ?? this.notifications,
    );
  }

  Map<String, dynamic> toPreferencesMap() {
    return {
      'themeMode': themeMode.name,
      'accentColor': accentColor.id,
      'textScale': textScale,
      'shapeStyle': shapeStyle.name,
      'languageCode': languageCode,
    };
  }

  String get appearanceSummary {
    final colorName = accentColor.name;
    final textSizeLabel = TextScalePreset.getLabelForScale(textScale);
    final shapeLabel = shapeStyle == ShapeStyle.rounded
        ? 'Rounded'
        : (shapeStyle == ShapeStyle.soft ? 'Soft' : 'Crisp');
    return '$colorName \u00b7 $textSizeLabel \u00b7 $shapeLabel';
  }

  String get languageName {
    switch (languageCode) {
      case 'hi':
        return 'Hindi (\u0939\u093f\u0928\u094d\u0926\u0940)';
      case 'en':
      default:
        return 'English (US)';
    }
  }

  String get notificationsSummary {
    if (!notifications.pushEnabled) {
      return 'Push disabled';
    }
    int active = 0;
    if (notifications.verificationCompleted) active++;
    if (notifications.verificationFailed) active++;
    if (notifications.documentProcessing) active++;
    if (notifications.soundsAndVibration) active++;
    return 'Push enabled \u00b7 $active active';
  }
}

class SettingChangeDiff {
  final String key;
  final String title;
  final String oldValue;
  final String newValue;
  final IconData icon;

  const SettingChangeDiff({
    required this.key,
    required this.title,
    required this.oldValue,
    required this.newValue,
    required this.icon,
  });
}
