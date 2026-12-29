import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/core/theme/theme_extensions.dart';
import 'package:veritas/core/theme/verdict_colors.dart';
import 'package:veritas/features/settings/domain/models/settings_models.dart';
import 'package:veritas/features/settings/presentation/providers/settings_draft_provider.dart';
import 'package:veritas/features/settings/presentation/widgets/pending_changes_bar.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/depth_card.dart';

class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draftState = ref.watch(settingsDraftProvider);
    final draft = draftState.draft;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    final verdict = isDark ? VerdictColors.dark : VerdictColors.light;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Appearance'),
      ),
      bottomNavigationBar: const PendingChangesBar(),
      body: Stack(
        children: [
          const Positioned.fill(child: AppBackground()),
          ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            children: [
              // 1. LIVE PREVIEW CARD
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'LIVE PREVIEW',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: AppTokens.textSecondaryDark,
                  ),
                ),
              ),
              DepthCard(
                padding: const EdgeInsets.all(16),
                borderRadius: draft.shapeStyle == ShapeStyle.rounded
                    ? 20.0
                    : (draft.shapeStyle == ShapeStyle.soft ? 12.0 : 4.0),
                enableTilt: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.remove_red_eye_outlined, size: 12, color: colors.primary),
                              const SizedBox(width: 4),
                              Text(
                                'PREVIEW',
                                style: TextStyle(
                                  color: colors.primary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: verdict.supported.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'SUPPORTED \u00b7 94%',
                            style: TextStyle(
                              color: verdict.supported,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'The James Webb Space Telescope detected clear atmospheric water vapor on WASP-96b.',
                      style: TextStyle(
                        fontSize: 14 * draft.textScale,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Corroborated by NASA exoplanet transmission spectra release data.',
                      style: TextStyle(
                        fontSize: 12 * draft.textScale,
                        color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: draft.accentColor.gradient,
                        borderRadius: BorderRadius.circular(
                          draft.shapeStyle == ShapeStyle.rounded
                              ? 12.0
                              : (draft.shapeStyle == ShapeStyle.soft ? 8.0 : 4.0),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.verified_outlined, color: Colors.white, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            'Accent Style: ${draft.accentColor.name}',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12 * draft.textScale,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // 2. THEME MODE (Light / Dark / System)
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'THEME MODE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: AppTokens.textSecondaryDark,
                  ),
                ),
              ),
              DepthCard(
                padding: const EdgeInsets.all(4),
                borderRadius: AppTokens.radius16,
                enableTilt: false,
                child: Row(
                  children: [
                    _buildThemeModeOption(
                      context,
                      ref,
                      title: 'System',
                      icon: Icons.brightness_auto_rounded,
                      mode: ThemeMode.system,
                      selected: draft.themeMode == ThemeMode.system,
                      key: const Key('appearance_theme_system'),
                    ),
                    _buildThemeModeOption(
                      context,
                      ref,
                      title: 'Light',
                      icon: Icons.light_mode_rounded,
                      mode: ThemeMode.light,
                      selected: draft.themeMode == ThemeMode.light,
                      key: const Key('appearance_theme_light'),
                    ),
                    _buildThemeModeOption(
                      context,
                      ref,
                      title: 'Dark',
                      icon: Icons.dark_mode_rounded,
                      mode: ThemeMode.dark,
                      selected: draft.themeMode == ThemeMode.dark,
                      key: const Key('appearance_theme_dark'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // 3. THEME COLOUR SWATCHES
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'THEME COLOUR',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: AppTokens.textSecondaryDark,
                      ),
                    ),
                    Text(
                      draft.accentColor.name,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: draft.accentColor.color,
                      ),
                    ),
                  ],
                ),
              ),
              DepthCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                borderRadius: AppTokens.radius16,
                enableTilt: false,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: AppAccentColor.values.map((swatch) {
                    final isSelected = draft.accentColor == swatch;
                    return GestureDetector(
                      key: Key('theme_color_swatch_${swatch.id}'),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(settingsDraftProvider.notifier).updateDraftAccentColor(swatch);
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutBack,
                            width: isSelected ? 46 : 38,
                            height: isSelected ? 46 : 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: swatch.color,
                              border: Border.all(
                                color: isSelected ? Colors.white : Colors.transparent,
                                width: isSelected ? 3 : 0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: swatch.color.withValues(alpha: isSelected ? 0.6 : 0.25),
                                  blurRadius: isSelected ? 12 : 4,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: isSelected
                                ? const Icon(Icons.check_rounded, color: Colors.white, size: 22)
                                : null,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            swatch.name,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                              color: isSelected
                                  ? (isDark ? Colors.white : Colors.black87)
                                  : (isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 24),

              // 4. TEXT SIZE
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'TEXT SIZE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: AppTokens.textSecondaryDark,
                      ),
                    ),
                    Text(
                      TextScalePreset.getLabelForScale(draft.textScale),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              DepthCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                borderRadius: AppTokens.radius16,
                enableTilt: false,
                child: Row(
                  children: TextScalePreset.presets.map((preset) {
                    final isSelected = (draft.textScale - preset.scale).abs() < 0.05;
                    return Expanded(
                      child: GestureDetector(
                        key: Key('text_size_option_${preset.label.toLowerCase().replaceAll(" ", "_")}'),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref.read(settingsDraftProvider.notifier).updateDraftTextScale(preset.scale);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? colors.primary.withValues(alpha: 0.15)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(AppTokens.radius12),
                            border: Border.all(
                              color: isSelected
                                  ? colors.primary.withValues(alpha: 0.5)
                                  : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'Aa',
                                style: TextStyle(
                                  fontSize: 15 * preset.scale,
                                  fontWeight: FontWeight.w800,
                                  color: isSelected
                                      ? colors.primary
                                      : (isDark ? Colors.white70 : Colors.black87),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                preset.label,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                                  color: isSelected
                                      ? colors.primary
                                      : (isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 24),

              // 5. UI STYLE (CORNER RADII)
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'UI STYLE (CORNER RADIUS)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: AppTokens.textSecondaryDark,
                  ),
                ),
              ),
              Row(
                children: [
                  _buildShapeCard(
                    context,
                    ref,
                    title: 'Rounded',
                    radius: 20.0,
                    style: ShapeStyle.rounded,
                    selected: draft.shapeStyle == ShapeStyle.rounded,
                    key: const Key('ui_style_rounded'),
                  ),
                  const SizedBox(width: 10),
                  _buildShapeCard(
                    context,
                    ref,
                    title: 'Soft',
                    radius: 12.0,
                    style: ShapeStyle.soft,
                    selected: draft.shapeStyle == ShapeStyle.soft,
                    key: const Key('ui_style_soft'),
                  ),
                  const SizedBox(width: 10),
                  _buildShapeCard(
                    context,
                    ref,
                    title: 'Crisp',
                    radius: 4.0,
                    style: ShapeStyle.crisp,
                    selected: draft.shapeStyle == ShapeStyle.crisp,
                    key: const Key('ui_style_crisp'),
                  ),
                ],
              ),
              const SizedBox(height: 32),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildThemeModeOption(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required IconData icon,
    required ThemeMode mode,
    required bool selected,
    required Key key,
  }) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Expanded(
      child: GestureDetector(
        key: key,
        onTap: () {
          HapticFeedback.selectionClick();
          ref.read(settingsDraftProvider.notifier).updateDraftThemeMode(mode);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? colors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTokens.radius12),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected
                    ? Colors.white
                    : (isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? Colors.white
                      : (isDark ? Colors.white70 : Colors.black87),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShapeCard(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required double radius,
    required ShapeStyle style,
    required bool selected,
    required Key key,
  }) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Expanded(
      child: GestureDetector(
        key: key,
        onTap: () {
          HapticFeedback.selectionClick();
          ref.read(settingsDraftProvider.notifier).updateDraftShapeStyle(style);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected
                ? colors.primary.withValues(alpha: 0.12)
                : (isDark ? const Color(0xFF161626) : Colors.white),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: selected ? colors.primary : (isDark ? AppTokens.borderDark : AppTokens.borderLight),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              // Mini shape preview container
              Container(
                width: 38,
                height: 28,
                decoration: BoxDecoration(
                  color: selected
                      ? colors.primary.withValues(alpha: 0.3)
                      : (isDark ? const Color(0xFF28283E) : const Color(0xFFE2E8F0)),
                  borderRadius: BorderRadius.circular(radius * 0.5),
                  border: Border.all(
                    color: selected ? colors.primary : Colors.transparent,
                    width: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? colors.primary : null,
                ),
              ),
              Text(
                '${radius.toInt()}dp',
                style: TextStyle(
                  fontSize: 10,
                  color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
