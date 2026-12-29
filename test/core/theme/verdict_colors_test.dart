import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/core/theme/app_theme.dart';

void main() {
  group('VerdictColors ThemeExtension Tests', () {
    test('Light theme contains VerdictColors.light extension', () {
      final theme = AppTheme.lightTheme;
      final extension = theme.extension<VerdictColors>();

      expect(extension, isNotNull);
      expect(extension!.supported, equals(const Color(0xFF2E9D5B)));
      expect(extension.contradicted, equals(const Color(0xFFD64545)));
      expect(extension.unsupported, equals(const Color(0xFFD99A2B)));
    });

    test('Dark theme contains VerdictColors.dark extension', () {
      final theme = AppTheme.darkTheme;
      final extension = theme.extension<VerdictColors>();

      expect(extension, isNotNull);
      expect(extension!.supported, equals(const Color(0xFF2E9D5B)));
      expect(extension.contradicted, equals(const Color(0xFFD64545)));
      expect(extension.unsupported, equals(const Color(0xFFD99A2B)));
    });

    test('VerdictColors copyWith works correctly', () {
      const original = VerdictColors.light;
      final modified = original.copyWith(
        supported: const Color(0xFF00FF00),
      );

      expect(modified.supported, equals(const Color(0xFF00FF00)));
      expect(modified.contradicted, equals(original.contradicted));
      expect(modified.unsupported, equals(original.unsupported));
    });

    test('VerdictColors lerp linearly interpolates between themes', () {
      const light = VerdictColors.light;
      const dark = VerdictColors.dark;

      final mid = light.lerp(dark, 0.5);
      expect(mid.supported, equals(Color.lerp(light.supported, dark.supported, 0.5)));
      expect(mid.contradicted, equals(Color.lerp(light.contradicted, dark.contradicted, 0.5)));
      expect(mid.unsupported, equals(Color.lerp(light.unsupported, dark.unsupported, 0.5)));
    });

    testWidgets('Context extension retrieves VerdictColors accurately in widget tree',
        (tester) async {
      late VerdictColors capturedColors;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) {
              capturedColors = context.verdictColors;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(capturedColors, isNotNull);
      expect(capturedColors.supported, equals(const Color(0xFF2E9D5B)));
    });
  });
}
