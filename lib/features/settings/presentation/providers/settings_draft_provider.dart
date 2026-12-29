import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/core/theme/app_theme.dart';
import 'package:veritas/features/settings/data/repositories/settings_repository.dart';
import 'package:veritas/features/settings/domain/models/settings_models.dart';
import 'package:veritas/features/settings/presentation/providers/settings_provider.dart';

class SettingsDraftState {
  final AppSettings persisted;
  final AppSettings draft;

  const SettingsDraftState({
    required this.persisted,
    required this.draft,
  });

  bool get hasChanges => diffs.isNotEmpty;
  int get pendingCount => diffs.length;

  List<SettingChangeDiff> get diffs {
    final list = <SettingChangeDiff>[];

    // Theme mode
    if (draft.themeMode != persisted.themeMode) {
      list.add(SettingChangeDiff(
        key: 'themeMode',
        title: 'Theme Mode',
        oldValue: _themeModeLabel(persisted.themeMode),
        newValue: _themeModeLabel(draft.themeMode),
        icon: Icons.brightness_6_rounded,
      ));
    }

    // Accent colour
    if (draft.accentColor != persisted.accentColor) {
      list.add(SettingChangeDiff(
        key: 'accentColor',
        title: 'Theme Colour',
        oldValue: persisted.accentColor.name,
        newValue: draft.accentColor.name,
        icon: Icons.palette_outlined,
      ));
    }

    // Text size
    if ((draft.textScale - persisted.textScale).abs() > 0.01) {
      list.add(SettingChangeDiff(
        key: 'textScale',
        title: 'Text Size',
        oldValue: TextScalePreset.getLabelForScale(persisted.textScale),
        newValue: TextScalePreset.getLabelForScale(draft.textScale),
        icon: Icons.format_size_rounded,
      ));
    }

    // UI corner style
    if (draft.shapeStyle != persisted.shapeStyle) {
      list.add(SettingChangeDiff(
        key: 'shapeStyle',
        title: 'UI Style (Corner Radius)',
        oldValue: _shapeStyleLabel(persisted.shapeStyle),
        newValue: _shapeStyleLabel(draft.shapeStyle),
        icon: Icons.rounded_corner_rounded,
      ));
    }

    // Language
    if (draft.languageCode != persisted.languageCode) {
      list.add(SettingChangeDiff(
        key: 'languageCode',
        title: 'Language',
        oldValue: _languageLabel(persisted.languageCode),
        newValue: _languageLabel(draft.languageCode),
        icon: Icons.language_rounded,
      ));
    }

    // Notifications
    final oldN = persisted.notifications;
    final newN = draft.notifications;
    if (oldN.pushEnabled != newN.pushEnabled) {
      list.add(SettingChangeDiff(
        key: 'notif_push',
        title: 'Push Notifications (Master)',
        oldValue: oldN.pushEnabled ? 'Enabled' : 'Disabled',
        newValue: newN.pushEnabled ? 'Enabled' : 'Disabled',
        icon: Icons.notifications_active_outlined,
      ));
    }
    if (oldN.verificationCompleted != newN.verificationCompleted) {
      list.add(SettingChangeDiff(
        key: 'notif_completed',
        title: 'Verification Completed Alert',
        oldValue: oldN.verificationCompleted ? 'On' : 'Off',
        newValue: newN.verificationCompleted ? 'On' : 'Off',
        icon: Icons.task_alt_rounded,
      ));
    }
    if (oldN.verificationFailed != newN.verificationFailed) {
      list.add(SettingChangeDiff(
        key: 'notif_failed',
        title: 'Verification Failed Alert',
        oldValue: oldN.verificationFailed ? 'On' : 'Off',
        newValue: newN.verificationFailed ? 'On' : 'Off',
        icon: Icons.error_outline_rounded,
      ));
    }
    if (oldN.documentProcessing != newN.documentProcessing) {
      list.add(SettingChangeDiff(
        key: 'notif_doc',
        title: 'Document Processing Alert',
        oldValue: oldN.documentProcessing ? 'On' : 'Off',
        newValue: newN.documentProcessing ? 'On' : 'Off',
        icon: Icons.description_outlined,
      ));
    }
    if (oldN.soundsAndVibration != newN.soundsAndVibration) {
      list.add(SettingChangeDiff(
        key: 'notif_sound',
        title: 'Sounds & Vibration',
        oldValue: oldN.soundsAndVibration ? 'On' : 'Off',
        newValue: newN.soundsAndVibration ? 'On' : 'Off',
        icon: Icons.volume_up_outlined,
      ));
    }

    return list;
  }

  static String _themeModeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System';
    }
  }

  static String _shapeStyleLabel(ShapeStyle style) {
    switch (style) {
      case ShapeStyle.rounded:
        return 'Rounded (20dp)';
      case ShapeStyle.soft:
        return 'Soft (12dp)';
      case ShapeStyle.crisp:
        return 'Crisp (4dp)';
    }
  }

  static String _languageLabel(String code) {
    return code == 'hi' ? 'Hindi (\u0939\u093f\u0928\u094d\u0926\u0940)' : 'English';
  }

  SettingsDraftState copyWith({
    AppSettings? persisted,
    AppSettings? draft,
  }) {
    return SettingsDraftState(
      persisted: persisted ?? this.persisted,
      draft: draft ?? this.draft,
    );
  }
}

class SettingsDraftNotifier extends StateNotifier<SettingsDraftState> {
  final SettingsRepository _repository;
  final Ref _ref;

  SettingsDraftNotifier(this._repository, this._ref)
      : super(
          SettingsDraftState(
            persisted: _repository.getSettings(),
            draft: _repository.getSettings(),
          ),
        );

  void updateDraftThemeMode(ThemeMode mode) {
    state = state.copyWith(
      draft: state.draft.copyWith(themeMode: mode),
    );
  }

  void updateDraftAccentColor(AppAccentColor color) {
    state = state.copyWith(
      draft: state.draft.copyWith(accentColor: color),
    );
  }

  void updateDraftTextScale(double scale) {
    state = state.copyWith(
      draft: state.draft.copyWith(textScale: scale),
    );
  }

  void updateDraftShapeStyle(ShapeStyle shape) {
    state = state.copyWith(
      draft: state.draft.copyWith(shapeStyle: shape),
    );
  }

  void updateDraftLanguage(String code) {
    state = state.copyWith(
      draft: state.draft.copyWith(languageCode: code),
    );
  }

  void updateDraftNotifications(AppNotificationPreferences notifications) {
    state = state.copyWith(
      draft: state.draft.copyWith(notifications: notifications),
    );
  }

  void discardDraft() {
    state = state.copyWith(
      draft: state.persisted,
    );
  }

  Future<void> applyDraft() async {
    final toSave = state.draft;
    await _repository.saveSettings(toSave);
    state = state.copyWith(
      persisted: toSave,
      draft: toSave,
    );
    // Sync with existing themeModeProvider
    _ref.read(themeModeProvider.notifier).setThemeMode(toSave.themeMode);
  }

  Future<void> applyImmediateThemeMode(ThemeMode mode) async {
    final updated = state.persisted.copyWith(themeMode: mode);
    await _repository.saveSettings(updated);
    state = SettingsDraftState(
      persisted: updated,
      draft: updated,
    );
    _ref.read(themeModeProvider.notifier).setThemeMode(mode);
  }
}

final settingsDraftProvider =
    StateNotifierProvider<SettingsDraftNotifier, SettingsDraftState>((ref) {
  final repository = ref.watch(settingsRepositoryProvider);
  return SettingsDraftNotifier(repository, ref);
});

/// Returns the active ThemeData for light mode (live previewing the draft)
final activeLightThemeProvider = Provider<ThemeData>((ref) {
  final draftState = ref.watch(settingsDraftProvider);
  final draft = draftState.draft;
  return AppTheme.buildTheme(
    brightness: Brightness.light,
    accentColor: draft.accentColor.color,
    textScale: draft.textScale,
    shapeStyle: draft.shapeStyle,
  );
});

/// Returns the active ThemeData for dark mode (live previewing the draft)
final activeDarkThemeProvider = Provider<ThemeData>((ref) {
  final draftState = ref.watch(settingsDraftProvider);
  final draft = draftState.draft;
  return AppTheme.buildTheme(
    brightness: Brightness.dark,
    accentColor: draft.accentColor.color,
    textScale: draft.textScale,
    shapeStyle: draft.shapeStyle,
  );
});

/// Returns the active Locale (live previewing the draft)
final activeLocaleProvider = Provider<Locale>((ref) {
  final draftState = ref.watch(settingsDraftProvider);
  return Locale(draftState.draft.languageCode);
});
