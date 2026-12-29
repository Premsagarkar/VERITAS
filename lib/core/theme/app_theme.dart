import 'package:flutter/material.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/core/theme/theme_extensions.dart';
import 'package:veritas/core/theme/verdict_colors.dart';

export 'package:veritas/core/theme/theme_extensions.dart';
export 'package:veritas/core/theme/verdict_colors.dart';

class AppTheme {
  static const String fontFamily = 'Nunito';

  // Builder that creates ThemeData dynamically based on brightness, accent, textScale, and shapeStyle
  static ThemeData buildTheme({
    required Brightness brightness,
    Color? accentColor,
    double textScale = 1.0,
    ShapeStyle shapeStyle = ShapeStyle.rounded,
  }) {
    final isDark = brightness == Brightness.dark;
    final radii = AppRadiiExtension.fromStyle(shapeStyle);
    Color primaryCol;
    Color primaryDarkCol;
    Color primaryLightCol;
    LinearGradient primaryGrad;

    if (accentColor != null) {
      primaryCol = accentColor;
      final hsl = HSLColor.fromColor(accentColor);
      primaryDarkCol = hsl.withLightness((hsl.lightness - 0.15).clamp(0.0, 1.0)).toColor();
      primaryLightCol = hsl.withLightness((hsl.lightness + 0.15).clamp(0.0, 1.0)).toColor();
      primaryGrad = LinearGradient(
        colors: [primaryDarkCol, primaryCol],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    } else {
      primaryCol = isDark ? const Color(0xFF9B86F0) : const Color(0xFF5B3FA6);
      primaryDarkCol = isDark ? const Color(0xFF3B2A7A) : const Color(0xFF2E1F63);
      primaryLightCol = isDark ? const Color(0xFFBCAAF8) : const Color(0xFF9B86F0);
      primaryGrad = isDark
          ? const LinearGradient(
              colors: [Color(0xFF4A348F), Color(0xFF6E56C4)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            )
          : AppTokens.primaryGradient;
    }

    final baseColors = isDark ? AppColorsExtension.dark : AppColorsExtension.light;
    final colors = baseColors.copyWith(
      primary: primaryCol,
      primaryDark: primaryDarkCol,
      primaryLight: primaryLightCol,
      primaryGradient: primaryGrad,
    );

    final shadows = isDark ? AppShadowsExtension.dark : AppShadowsExtension.light;
    final verdict = isDark ? VerdictColors.dark : VerdictColors.light;

    final colorScheme = isDark
        ? ColorScheme.dark(
            primary: colors.primary,
            onPrimary: Colors.white,
            primaryContainer: colors.primaryDark,
            onPrimaryContainer: colors.primaryLight,
            secondary: colors.softLavender,
            onSecondary: colors.primaryDark,
            surface: colors.surface,
            onSurface: colors.text,
            error: verdict.contradicted,
            onError: Colors.white,
            outline: colors.border,
            outlineVariant: const Color(0xFF33304A),
          )
        : ColorScheme.light(
            primary: colors.primary,
            onPrimary: Colors.white,
            primaryContainer: colors.softLavender,
            onPrimaryContainer: colors.primaryDark,
            secondary: colors.primaryDark,
            onSecondary: Colors.white,
            surface: colors.surface,
            onSurface: colors.text,
            error: verdict.contradicted,
            onError: Colors.white,
            outline: colors.border,
            outlineVariant: const Color(0xFFDDD7EE),
          );

    final baseTextTheme = _buildTextTheme(
      isDark: isDark,
      textColor: colors.text,
      mutedColor: colors.textMuted,
      textScale: textScale,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.background,
      fontFamily: fontFamily,
      textTheme: baseTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: colors.text,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: colors.text,
          fontSize: 18 * textScale,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radii.card),
          side: BorderSide(color: colors.border, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radii.button),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 16 * textScale,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.text,
          minimumSize: const Size(double.infinity, 56),
          side: BorderSide(color: colors.border, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radii.button),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 16 * textScale,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.primary,
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14 * textScale,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radii.field),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radii.field),
          borderSide: BorderSide(color: colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radii.field),
          borderSide: BorderSide(color: colors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radii.field),
          borderSide: BorderSide(color: verdict.contradicted),
        ),
        hintStyle: TextStyle(
          color: colors.textMuted,
          fontSize: 15 * textScale,
          fontFamily: fontFamily,
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[
        colors,
        radii,
        const AppSpacingExtension(),
        shadows,
        const AppMotionExtension(),
        verdict,
        isDark ? VeritasThemeExtension.dark : VeritasThemeExtension.light,
      ],
    );
  }

  static TextTheme _buildTextTheme({
    required bool isDark,
    required Color textColor,
    required Color mutedColor,
    required double textScale,
  }) {
    return TextTheme(
      displayLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 34 * textScale,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        color: textColor,
        height: 1.2,
      ),
      displayMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 28 * textScale,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: textColor,
        height: 1.25,
      ),
      displaySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 24 * textScale,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: textColor,
        height: 1.3,
      ),
      headlineMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 20 * textScale,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: textColor,
        height: 1.35,
      ),
      headlineSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 18 * textScale,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: textColor,
        height: 1.4,
      ),
      titleLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 17 * textScale,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
        color: textColor,
        height: 1.4,
      ),
      titleMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15 * textScale,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: textColor,
        height: 1.45,
      ),
      titleSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14 * textScale,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: mutedColor,
        height: 1.45,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 16 * textScale,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: textColor,
        height: 1.5,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14 * textScale,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: mutedColor,
        height: 1.5,
      ),
      bodySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12 * textScale,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
        color: mutedColor,
        height: 1.5,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15 * textScale,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
        color: textColor,
      ),
      labelMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12 * textScale,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
        color: mutedColor,
      ),
      labelSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 11 * textScale,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        color: mutedColor,
      ),
    );
  }

  // Pre-configured themes for immediate access
  static ThemeData get lightTheme => buildTheme(brightness: Brightness.light);
  static ThemeData get darkTheme => buildTheme(brightness: Brightness.dark);
}
