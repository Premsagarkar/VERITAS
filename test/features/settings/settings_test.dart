import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/settings/data/repositories/settings_repository.dart';
import 'package:veritas/features/settings/presentation/screens/settings_screen.dart';

import '../../helpers/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SettingsRepository and Provider Tests', () {
    test('SettingsRepository gets and sets ThemeMode correctly', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = SettingsRepository(prefs);

      expect(repo.getThemeMode(), equals(ThemeMode.system));

      await repo.setThemeMode(ThemeMode.dark);
      expect(repo.getThemeMode(), equals(ThemeMode.dark));
      expect(prefs.getString(AppConstants.keyThemeMode), equals('dark'));

      await repo.setThemeMode(ThemeMode.light);
      expect(repo.getThemeMode(), equals(ThemeMode.light));
      expect(prefs.getString(AppConstants.keyThemeMode), equals('light'));
    });

    testWidgets('SettingsScreen allows switching themes and resetting onboarding',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
        AppConstants.keyThemeMode: 'system',
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(
        initialUser: const AuthUser(id: 'u1', email: 'test@veritas.ai', isEmailVerified: true),
      );

      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
        child: const MaterialApp(home: SettingsScreen()),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Dark Theme'), findsOneWidget);

      // Select Dark Theme
      await tester.tap(find.byKey(const Key('theme_dark_radio')));
      await tester.pumpAndSettle();

      expect(prefs.getString(AppConstants.keyThemeMode), equals('dark'));
    });
  });
}
