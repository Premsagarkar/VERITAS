import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/features/settings/presentation/providers/settings_draft_provider.dart';
import 'package:veritas/features/settings/presentation/providers/settings_provider.dart';
import 'package:veritas/features/settings/presentation/screens/appearance_screen.dart';
import 'package:veritas/features/settings/presentation/screens/language_screen.dart';
import 'package:veritas/features/settings/presentation/screens/notifications_screen.dart';
import 'package:veritas/features/settings/presentation/screens/privacy_screen.dart';
import 'package:veritas/features/settings/presentation/screens/security_screen.dart';
import 'package:veritas/features/settings/presentation/screens/settings_screen.dart';
import 'package:veritas/l10n/app_localizations.dart';

import '../../helpers/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> saveScreenshot(WidgetTester tester, String filename) async {
    await tester.runAsync(() async {
      final finder = find.byKey(const Key('proof_root'));
      final RenderRepaintBoundary boundary =
          tester.renderObject(finder) as RenderRepaintBoundary;
      final ui.Image image = await boundary.toImage(pixelRatio: 1.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('shots/$filename.png');
      file.writeAsBytesSync(byteData!.buffer.asUint8List());
    });
  }

  Widget buildProofApp({
    required SharedPreferences prefs,
    required Widget child,
    ThemeMode themeMode = ThemeMode.light,
    Locale locale = const Locale('en'),
  }) {
    final mockAuth = MockAuthRepository(
      initialUser: const AuthUser(
        id: 'u-proof-01',
        email: 'alex@veritas.ai',
        displayName: 'Alex Veritas',
        isEmailVerified: true,
      ),
    );

    return ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authRepositoryProvider.overrideWithValue(mockAuth),
      ],
      child: Consumer(
        builder: (context, ref, _) {
          final lightTheme = ref.watch(activeLightThemeProvider);
          final darkTheme = ref.watch(activeDarkThemeProvider);
          final activeLocale = ref.watch(activeLocaleProvider);

          return MaterialApp(
            key: ValueKey(child.runtimeType),
            theme: lightTheme,
            darkTheme: darkTheme,
            themeMode: themeMode,
            locale: activeLocale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: RepaintBoundary(
              key: const Key('proof_root'),
              child: child,
            ),
          );
        },
      ),
    );
  }

  testWidgets('Render high-res proof screenshots for Settings experience',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({
      AppConstants.keyThemeMode: 'light',
    });
    final prefs = await SharedPreferences.getInstance();

    // 1. Settings Light Mode
    await tester.pumpWidget(buildProofApp(
      prefs: prefs,
      child: const SettingsScreen(),
      themeMode: ThemeMode.light,
    ));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'proof_settings_light');

    // 2. Settings Dark Mode
    await tester.pumpWidget(buildProofApp(
      prefs: prefs,
      child: const SettingsScreen(),
      themeMode: ThemeMode.dark,
    ));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'proof_settings_dark');

    // 3. Appearance Default & Swatches
    await tester.pumpWidget(buildProofApp(
      prefs: prefs,
      child: const AppearanceScreen(),
      themeMode: ThemeMode.light,
    ));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'proof_appearance_swatches');

    // Tap Blue swatch to create pending draft change
    await tester.tap(find.byKey(const Key('theme_color_swatch_blue')));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'proof_pending_changes_bar');

    // 4. Review Changes Bottom Sheet
    await tester.tap(find.byKey(const Key('pending_changes_review_button')));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'proof_review_sheet');

    // 5. Language Screen
    await tester.pumpWidget(buildProofApp(
      prefs: prefs,
      child: const LanguageScreen(),
      themeMode: ThemeMode.light,
    ));
    await tester.pumpAndSettle();
    // Switch to Hindi to show greeting crossfade
    final hiRow = find.byKey(const Key('language_row_hi'));
    await tester.ensureVisible(hiRow);
    await tester.pumpAndSettle();
    await tester.tap(hiRow);
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'proof_language_greeting');

    // 6. Notifications Screen
    await tester.pumpWidget(buildProofApp(
      prefs: prefs,
      child: const NotificationsScreen(),
      themeMode: ThemeMode.light,
    ));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'proof_notifications');

    // 7. Privacy Screen
    await tester.pumpWidget(buildProofApp(
      prefs: prefs,
      child: const PrivacyScreen(),
      themeMode: ThemeMode.light,
    ));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'proof_privacy');

    // 8. Security Screen
    await tester.pumpWidget(buildProofApp(
      prefs: prefs,
      child: const SecurityScreen(),
      themeMode: ThemeMode.light,
    ));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'proof_security');
  });
}
