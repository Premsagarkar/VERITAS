import 'package:flutter/material.dart';

/// Central design tokens for VERITAS — Stripe/Linear-grade SaaS aesthetics.
class AppTokens {
  // Spacing Scale
  static const double s4 = 4.0;
  static const double s8 = 8.0;
  static const double s12 = 12.0;
  static const double s16 = 16.0;
  static const double s20 = 20.0;
  static const double s24 = 24.0;
  static const double s32 = 32.0;
  static const double s48 = 48.0;
  static const double s64 = 64.0;

  static const double space4 = s4;
  static const double space8 = s8;
  static const double space12 = s12;
  static const double space16 = s16;
  static const double space20 = s20;
  static const double space24 = s24;
  static const double space32 = s32;
  static const double space48 = s48;
  static const double space64 = s64;

  // Radii Scale
  static const double r8 = 8.0;
  static const double r10 = 10.0;
  static const double r12 = 12.0;
  static const double r14 = 14.0;
  static const double r16 = 16.0;
  static const double r18 = 18.0;
  static const double r20 = 20.0;
  static const double r24 = 24.0;
  static const double rPill = 999.0;

  static const double radius8 = r8;
  static const double radius10 = r10;
  static const double radius12 = r12;
  static const double radius14 = r14;
  static const double radius16 = r16;
  static const double radius18 = 18.0;
  static const double radius20 = r20;
  static const double radius24 = r24;
  static const double radiusPill = rPill;

  // Motion Durations
  static const Duration durationFast = Duration(milliseconds: 120);
  static const Duration durationBase = Duration(milliseconds: 220);
  static const Duration durationSlow = Duration(milliseconds: 380);
  static const Duration durationDrift = Duration(seconds: 20);

  // Motion Curves
  static const Curve curveEaseOut = Curves.easeOutCubic;
  static const Curve curveSpring = Curves.easeOutBack;
  static const Curve curveStandard = Curves.easeInOutCubic;

  // Core Brand Colors - Premium Purple Mobile Palette
  static const Color primaryPurple = Color(0xFF5B3FA6);
  static const Color primaryDark = Color(0xFF2E1F63);
  static const Color primaryLight = Color(0xFF9B86F0);
  static const Color softLavender = Color(0xFFECE8F7);
  static const Color accentCoral = Color(0xFFE8735A);

  // Aliases for backwards compatibility
  static const Color brandIndigo = primaryPurple;
  static const Color brandIndigoLight = primaryLight;
  static const Color indigoStart = Color(0xFF3B2A7A);
  static const Color indigoEnd = Color(0xFF5B4AA8);
  static const Color deepNavy = primaryDark;
  static const Color brandNavy = primaryDark;
  static const Color tealAccent = Color(0xFF2E9D5B);
  static const Color accentTeal = Color(0xFF2E9D5B);
  static const Color tealBright = Color(0xFF38B86E);
  static const Color cyanAccent = primaryLight;
  static const Color lavenderSoft = softLavender;
  static const Color coralAccent = accentCoral;
  static const Duration durationNormal = durationBase;
  static const Curve curveSpringy = curveSpring;

  // Background and Surfaces
  static const Color lightBg = Color(0xFFF6F5FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE6E2F2);

  static const Color darkBg = Color(0xFF0B0B14);
  static const Color darkSurface = Color(0xFF14141F);
  static const Color darkSurfaceElevated = Color(0xFF1E1E2E);
  static const Color darkBorder = Color(0xFF24243A);

  static const Color backgroundLight = lightBg;
  static const Color backgroundDark = darkBg;
  static const Color surfaceLight = lightSurface;
  static const Color surfaceDark = darkSurface;
  static const Color borderLight = lightBorder;
  static const Color borderDark = darkBorder;
  static const Color borderFocusLight = primaryPurple;
  static const Color borderFocusDark = primaryLight;

  // Verdict Colors (Semantic, fixed in every theme)
  static const Color verdictGreen = Color(0xFF2E9D5B);
  static const Color verdictRed = Color(0xFFD64545);
  static const Color verdictAmber = Color(0xFFD99A2B);

  // Text Colors
  static const Color textPrimaryLight = Color(0xFF1B1633);
  static const Color textPrimaryDark = Color(0xFFF5F3FB);
  static const Color textSecondaryLight = Color(0xFF6B6785);
  static const Color textSecondaryDark = Color(0xFF9E9AB3);
  static const Color textMutedLight = Color(0xFF6B6785);
  static const Color textMutedDark = Color(0xFF9E9AB3);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF3B2A7A), Color(0xFF5B4AA8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient purpleGradient = primaryGradient;
  static const LinearGradient indigoGradient = primaryGradient;

  static const LinearGradient primaryGradientHover = LinearGradient(
    colors: [Color(0xFF4A348F), Color(0xFF6E56C4)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient tealGradient = LinearGradient(
    colors: [Color(0xFF24854B), Color(0xFF2E9D5B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient heroDarkGradient = LinearGradient(
    colors: [Color(0xFF0B0B14), Color(0xFF2E1F63)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient heroLightGradient = LinearGradient(
    colors: [Color(0xFFECE8F7), Color(0xFFF6F5FA)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  // Fake light source highlight gradients
  static const LinearGradient lightHighlightBorder = LinearGradient(
    colors: [Colors.white, Color(0xFFE6E2F2)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient darkHighlightBorder = LinearGradient(
    colors: [Color(0x339B86F0), Color(0xFF24243A)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient borderHighlightLight = lightHighlightBorder;
  static const LinearGradient borderHighlightDark = darkHighlightBorder;

  // Layered Ambient & Key-Light Shadows
  static const List<BoxShadow> lightCardShadow = [
    BoxShadow(
      color: Color(0x080F172A),
      blurRadius: 4,
      offset: Offset(0, 1),
    ),
    BoxShadow(
      color: Color(0x0F0F172A),
      blurRadius: 16,
      offset: Offset(0, 6),
    ),
  ];

  static const List<BoxShadow> darkCardShadow = [
    BoxShadow(
      color: Color(0x40000000),
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
    BoxShadow(
      color: Color(0x66000000),
      blurRadius: 20,
      offset: Offset(0, 10),
    ),
  ];

  static const List<BoxShadow> elevationL1Light = [
    BoxShadow(
      color: Color(0x080F172A),
      blurRadius: 4,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> elevationL2Light = lightCardShadow;

  static const List<BoxShadow> elevationL3Light = [
    BoxShadow(
      color: Color(0x0A0F172A),
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
    BoxShadow(
      color: Color(0x140F172A),
      blurRadius: 24,
      offset: Offset(0, 12),
    ),
  ];

  static const List<BoxShadow> elevationL1Dark = [
    BoxShadow(
      color: Color(0x33000000),
      blurRadius: 4,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> elevationL2Dark = darkCardShadow;

  static const List<BoxShadow> elevationL3Dark = [
    BoxShadow(
      color: Color(0x40000000),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
    BoxShadow(
      color: Color(0x73000000),
      blurRadius: 28,
      offset: Offset(0, 14),
    ),
  ];

  static const List<BoxShadow> indigoGlowShadow = [
    BoxShadow(
      color: Color(0x554F46E5),
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
  ];

  static const List<BoxShadow> elevatedButtonShadow = [
    BoxShadow(
      color: Color(0x264F46E5),
      blurRadius: 10,
      offset: Offset(0, 4),
    ),
    BoxShadow(
      color: Color(0x1F4F46E5),
      blurRadius: 24,
      offset: Offset(0, 10),
    ),
  ];

  static const List<BoxShadow> floatingNavShadow = [
    BoxShadow(
      color: Color(0x1A0F172A),
      blurRadius: 20,
      offset: Offset(0, 8),
    ),
    BoxShadow(
      color: Color(0x140F172A),
      blurRadius: 40,
      offset: Offset(0, 16),
    ),
  ];
}

/// Theme extension providing access to VERITAS SaaS design tokens and gradients.
class VeritasThemeExtension extends ThemeExtension<VeritasThemeExtension> {
  final LinearGradient primaryGradient;
  final LinearGradient highlightBorder;
  final List<BoxShadow> cardShadow;
  final List<BoxShadow> buttonShadow;
  final Color surfaceElevated;
  final Color subtleBorder;

  const VeritasThemeExtension({
    required this.primaryGradient,
    required this.highlightBorder,
    required this.cardShadow,
    required this.buttonShadow,
    required this.surfaceElevated,
    required this.subtleBorder,
  });

  static const VeritasThemeExtension light = VeritasThemeExtension(
    primaryGradient: AppTokens.primaryGradient,
    highlightBorder: AppTokens.borderHighlightLight,
    cardShadow: AppTokens.lightCardShadow,
    buttonShadow: AppTokens.elevatedButtonShadow,
    surfaceElevated: AppTokens.lightSurfaceElevated,
    subtleBorder: AppTokens.lightBorder,
  );

  static const VeritasThemeExtension dark = VeritasThemeExtension(
    primaryGradient: AppTokens.primaryGradient,
    highlightBorder: AppTokens.borderHighlightDark,
    cardShadow: AppTokens.darkCardShadow,
    buttonShadow: AppTokens.elevatedButtonShadow,
    surfaceElevated: AppTokens.darkSurfaceElevated,
    subtleBorder: AppTokens.darkBorder,
  );

  @override
  ThemeExtension<VeritasThemeExtension> copyWith({
    LinearGradient? primaryGradient,
    LinearGradient? highlightBorder,
    List<BoxShadow>? cardShadow,
    List<BoxShadow>? buttonShadow,
    Color? surfaceElevated,
    Color? subtleBorder,
  }) {
    return VeritasThemeExtension(
      primaryGradient: primaryGradient ?? this.primaryGradient,
      highlightBorder: highlightBorder ?? this.highlightBorder,
      cardShadow: cardShadow ?? this.cardShadow,
      buttonShadow: buttonShadow ?? this.buttonShadow,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      subtleBorder: subtleBorder ?? this.subtleBorder,
    );
  }

  @override
  ThemeExtension<VeritasThemeExtension> lerp(
    covariant ThemeExtension<VeritasThemeExtension>? other,
    double t,
  ) {
    if (other is! VeritasThemeExtension) return this;
    return VeritasThemeExtension(
      primaryGradient: LinearGradient.lerp(primaryGradient, other.primaryGradient, t) ?? primaryGradient,
      highlightBorder: LinearGradient.lerp(highlightBorder, other.highlightBorder, t) ?? highlightBorder,
      cardShadow: t < 0.5 ? cardShadow : other.cardShadow,
      buttonShadow: t < 0.5 ? buttonShadow : other.buttonShadow,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t) ?? surfaceElevated,
      subtleBorder: Color.lerp(subtleBorder, other.subtleBorder, t) ?? subtleBorder,
    );
  }
}

extension VeritasThemeExtensionGetter on BuildContext {
  VeritasThemeExtension get veritasTheme =>
      Theme.of(this).extension<VeritasThemeExtension>() ?? VeritasThemeExtension.light;
}

