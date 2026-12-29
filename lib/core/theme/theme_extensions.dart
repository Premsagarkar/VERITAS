import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';

/// Corner radius preset styles for dynamic theme personalization.
enum ShapeStyle {
  rounded, // 20dp card, 16dp button, 14dp field
  soft,    // 12dp card, 10dp button, 10dp field
  crisp,   // 4dp card, 4dp button, 4dp field
}

@immutable
class AppColorsExtension extends ThemeExtension<AppColorsExtension> {
  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final LinearGradient primaryGradient;
  final Color softLavender;
  final Color background;
  final Color surface;
  final Color border;
  final Color text;
  final Color textMuted;
  final Color accentCoral;

  const AppColorsExtension({
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.primaryGradient,
    required this.softLavender,
    required this.background,
    required this.surface,
    required this.border,
    required this.text,
    required this.textMuted,
    required this.accentCoral,
  });

  static const light = AppColorsExtension(
    primary: Color(0xFF5B3FA6),
    primaryDark: Color(0xFF2E1F63),
    primaryLight: Color(0xFF9B86F0),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF3B2A7A), Color(0xFF5B4AA8)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    softLavender: Color(0xFFECE8F7),
    background: Color(0xFFF6F5FA),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE6E2F2),
    text: Color(0xFF1B1633),
    textMuted: Color(0xFF6B6785),
    accentCoral: Color(0xFFE8735A),
  );

  static const dark = AppColorsExtension(
    primary: Color(0xFF9B86F0),
    primaryDark: Color(0xFF3B2A7A),
    primaryLight: Color(0xFFBCAAF8),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF4A348F), Color(0xFF6E56C4)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    softLavender: Color(0xFF1E1A33),
    background: Color(0xFF0B0B14),
    surface: Color(0xFF14141F),
    border: Color(0xFF24243A),
    text: Color(0xFFF5F3FB),
    textMuted: Color(0xFF9E9AB3),
    accentCoral: Color(0xFFF28B74),
  );

  @override
  AppColorsExtension copyWith({
    Color? primary,
    Color? primaryDark,
    Color? primaryLight,
    LinearGradient? primaryGradient,
    Color? softLavender,
    Color? background,
    Color? surface,
    Color? border,
    Color? text,
    Color? textMuted,
    Color? accentCoral,
  }) {
    return AppColorsExtension(
      primary: primary ?? this.primary,
      primaryDark: primaryDark ?? this.primaryDark,
      primaryLight: primaryLight ?? this.primaryLight,
      primaryGradient: primaryGradient ?? this.primaryGradient,
      softLavender: softLavender ?? this.softLavender,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      border: border ?? this.border,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      accentCoral: accentCoral ?? this.accentCoral,
    );
  }

  @override
  AppColorsExtension lerp(ThemeExtension<AppColorsExtension>? other, double t) {
    if (other is! AppColorsExtension) return this;
    return AppColorsExtension(
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t)!,
      primaryLight: Color.lerp(primaryLight, other.primaryLight, t)!,
      primaryGradient: LinearGradient.lerp(primaryGradient, other.primaryGradient, t)!,
      softLavender: Color.lerp(softLavender, other.softLavender, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      border: Color.lerp(border, other.border, t)!,
      text: Color.lerp(text, other.text, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accentCoral: Color.lerp(accentCoral, other.accentCoral, t)!,
    );
  }
}

@immutable
class AppRadiiExtension extends ThemeExtension<AppRadiiExtension> {
  final double card;
  final double field;
  final double button;
  final double chip;
  final double header;

  const AppRadiiExtension({
    required this.card,
    required this.field,
    required this.button,
    required this.chip,
    required this.header,
  });

  static const rounded = AppRadiiExtension(
    card: 20.0,
    field: 14.0,
    button: 16.0,
    chip: 999.0,
    header: 32.0,
  );

  static const soft = AppRadiiExtension(
    card: 12.0,
    field: 10.0,
    button: 10.0,
    chip: 999.0,
    header: 20.0,
  );

  static const crisp = AppRadiiExtension(
    card: 4.0,
    field: 4.0,
    button: 4.0,
    chip: 4.0,
    header: 8.0,
  );

  factory AppRadiiExtension.fromStyle(ShapeStyle style) {
    switch (style) {
      case ShapeStyle.rounded:
        return rounded;
      case ShapeStyle.soft:
        return soft;
      case ShapeStyle.crisp:
        return crisp;
    }
  }

  @override
  AppRadiiExtension copyWith({
    double? card,
    double? field,
    double? button,
    double? chip,
    double? header,
  }) {
    return AppRadiiExtension(
      card: card ?? this.card,
      field: field ?? this.field,
      button: button ?? this.button,
      chip: chip ?? this.chip,
      header: header ?? this.header,
    );
  }

  @override
  AppRadiiExtension lerp(ThemeExtension<AppRadiiExtension>? other, double t) {
    if (other is! AppRadiiExtension) return this;
    return AppRadiiExtension(
      card: lerpDouble(card, other.card, t)!,
      field: lerpDouble(field, other.field, t)!,
      button: lerpDouble(button, other.button, t)!,
      chip: lerpDouble(chip, other.chip, t)!,
      header: lerpDouble(header, other.header, t)!,
    );
  }
}

@immutable
class AppSpacingExtension extends ThemeExtension<AppSpacingExtension> {
  final double xs;
  final double sm;
  final double md;
  final double lg;
  final double xl;

  const AppSpacingExtension({
    this.xs = 8.0,
    this.sm = 12.0,
    this.md = 16.0,
    this.lg = 24.0,
    this.xl = 32.0,
  });

  @override
  AppSpacingExtension copyWith({
    double? xs,
    double? sm,
    double? md,
    double? lg,
    double? xl,
  }) {
    return AppSpacingExtension(
      xs: xs ?? this.xs,
      sm: sm ?? this.sm,
      md: md ?? this.md,
      lg: lg ?? this.lg,
      xl: xl ?? this.xl,
    );
  }

  @override
  AppSpacingExtension lerp(ThemeExtension<AppSpacingExtension>? other, double t) {
    if (other is! AppSpacingExtension) return this;
    return AppSpacingExtension(
      xs: lerpDouble(xs, other.xs, t)!,
      sm: lerpDouble(sm, other.sm, t)!,
      md: lerpDouble(md, other.md, t)!,
      lg: lerpDouble(lg, other.lg, t)!,
      xl: lerpDouble(xl, other.xl, t)!,
    );
  }
}

@immutable
class AppShadowsExtension extends ThemeExtension<AppShadowsExtension> {
  final List<BoxShadow> cardShadow;
  final List<BoxShadow> buttonGlow;
  final List<BoxShadow> softShadow;

  const AppShadowsExtension({
    required this.cardShadow,
    required this.buttonGlow,
    required this.softShadow,
  });

  static const light = AppShadowsExtension(
    cardShadow: [
      BoxShadow(
        color: Color(0x143B2A7A),
        blurRadius: 24,
        offset: Offset(0, 8),
      ),
      BoxShadow(
        color: Color(0x0A1B1633),
        blurRadius: 8,
        offset: Offset(0, 2),
      ),
    ],
    buttonGlow: [
      BoxShadow(
        color: Color(0x385B3FA6),
        blurRadius: 18,
        offset: Offset(0, 6),
      ),
    ],
    softShadow: [
      BoxShadow(
        color: Color(0x0D1B1633),
        blurRadius: 12,
        offset: Offset(0, 4),
      ),
    ],
  );

  static const dark = AppShadowsExtension(
    cardShadow: [
      BoxShadow(
        color: Color(0x33000000),
        blurRadius: 24,
        offset: Offset(0, 10),
      ),
      BoxShadow(
        color: Color(0x1F9B86F0),
        blurRadius: 16,
        offset: Offset(0, 4),
      ),
    ],
    buttonGlow: [
      BoxShadow(
        color: Color(0x4D9B86F0),
        blurRadius: 20,
        offset: Offset(0, 6),
      ),
    ],
    softShadow: [
      BoxShadow(
        color: Color(0x40000000),
        blurRadius: 14,
        offset: Offset(0, 4),
      ),
    ],
  );

  @override
  AppShadowsExtension copyWith({
    List<BoxShadow>? cardShadow,
    List<BoxShadow>? buttonGlow,
    List<BoxShadow>? softShadow,
  }) {
    return AppShadowsExtension(
      cardShadow: cardShadow ?? this.cardShadow,
      buttonGlow: buttonGlow ?? this.buttonGlow,
      softShadow: softShadow ?? this.softShadow,
    );
  }

  @override
  AppShadowsExtension lerp(ThemeExtension<AppShadowsExtension>? other, double t) {
    if (other is! AppShadowsExtension) return this;
    return AppShadowsExtension(
      cardShadow: t < 0.5 ? cardShadow : other.cardShadow,
      buttonGlow: t < 0.5 ? buttonGlow : other.buttonGlow,
      softShadow: t < 0.5 ? softShadow : other.softShadow,
    );
  }
}

@immutable
class AppMotionExtension extends ThemeExtension<AppMotionExtension> {
  final Duration fast;
  final Duration base;
  final Duration slow;
  final Curve curve;

  const AppMotionExtension({
    this.fast = const Duration(milliseconds: 120),
    this.base = const Duration(milliseconds: 220),
    this.slow = const Duration(milliseconds: 380),
    this.curve = Curves.easeOutCubic,
  });

  @override
  AppMotionExtension copyWith({
    Duration? fast,
    Duration? base,
    Duration? slow,
    Curve? curve,
  }) {
    return AppMotionExtension(
      fast: fast ?? this.fast,
      base: base ?? this.base,
      slow: slow ?? this.slow,
      curve: curve ?? this.curve,
    );
  }

  @override
  AppMotionExtension lerp(ThemeExtension<AppMotionExtension>? other, double t) {
    if (other is! AppMotionExtension) return this;
    return AppMotionExtension(
      fast: t < 0.5 ? fast : other.fast,
      base: t < 0.5 ? base : other.base,
      slow: t < 0.5 ? slow : other.slow,
      curve: t < 0.5 ? curve : other.curve,
    );
  }
}

extension AppThemeContextExtensions on BuildContext {
  AppColorsExtension get appColors =>
      Theme.of(this).extension<AppColorsExtension>() ?? AppColorsExtension.light;

  AppRadiiExtension get appRadii =>
      Theme.of(this).extension<AppRadiiExtension>() ?? AppRadiiExtension.rounded;

  AppSpacingExtension get appSpacing =>
      Theme.of(this).extension<AppSpacingExtension>() ?? const AppSpacingExtension();

  AppShadowsExtension get appShadows =>
      Theme.of(this).extension<AppShadowsExtension>() ?? AppShadowsExtension.light;

  AppMotionExtension get appMotion =>
      Theme.of(this).extension<AppMotionExtension>() ?? const AppMotionExtension();
}
