import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/features/settings/data/repositories/settings_repository.dart';
import 'package:veritas/features/settings/presentation/providers/settings_draft_provider.dart';
import 'package:veritas/features/settings/presentation/providers/settings_provider.dart';
import 'package:veritas/features/settings/presentation/screens/appearance_screen.dart';
import 'package:veritas/features/settings/presentation/screens/language_screen.dart';
import 'package:veritas/features/settings/presentation/screens/notifications_screen.dart';
import 'package:veritas/features/settings/presentation/screens/privacy_screen.dart';
import 'package:veritas/features/settings/presentation/screens/security_screen.dart';
import 'package:veritas/features/settings/presentation/screens/settings_screen.dart';
import 'package:veritas/l10n/app_localizations.dart';

import '../test/helpers/test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> captureScreen(WidgetTester tester, String filename, [Finder? customFinder]) async {
    try {
      await tester.pumpAndSettle();
      final finder = customFinder ?? find.byKey(const Key('root_proof_boundary'));
      final RenderRepaintBoundary boundary =
          tester.renderObject(finder) as RenderRepaintBoundary;
      final ui.Image image = await boundary.toImage(pixelRatio: 1.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData != null) {
        final file = File('/sdcard/Android/data/com.veritas.app.veritas/files/shots/$filename.png');
        await file.writeAsBytes(byteData.buffer.asUint8List());
      }
    } catch (e) {
      debugPrint('captureScreen error: $e');
    }
  }

  Widget buildSettingsTestApp({
    required SharedPreferences prefs,
    required Widget child,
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
          final draftState = ref.watch(settingsDraftProvider);
          final lightTheme = ref.watch(activeLightThemeProvider);
          final darkTheme = ref.watch(activeDarkThemeProvider);
          final locale = ref.watch(activeLocaleProvider);

          return MaterialApp(
            theme: lightTheme,
            darkTheme: darkTheme,
            themeMode: draftState.draft.themeMode,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: RepaintBoundary(
              key: const Key('root_proof_boundary'),
              child: child,
            ),
          );
        },
      ),
    );
  }

  group('VERITAS Real Settings Experience Proof Flow', () {
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyThemeMode: 'light',
      });
      prefs = await SharedPreferences.getInstance();
    });

    testWidgets('Proof: Settings Light/Dark, Appearance Drafts, Review Sheet, Language & Notifications',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // 1. Settings Screen in Light Mode
      await tester.pumpWidget(buildSettingsTestApp(
        prefs: prefs,
        child: const SettingsScreen(),
      ));
      await tester.pumpAndSettle();
      await captureScreen(tester, 'proof_settings_light_mode');

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Light mode / Tap to go dark'), findsOneWidget);

      // 2. Toggle Theme to Dark Mode
      await tester.tap(find.byKey(const Key('theme_dark_radio')));
      await tester.pumpAndSettle();
      await captureScreen(tester, 'proof_settings_dark_mode');
      expect(prefs.getString(AppConstants.keyThemeMode), equals('dark'));

      // 3. Open Appearance Screen
      await tester.pumpWidget(buildSettingsTestApp(
        prefs: prefs,
        child: const AppearanceScreen(),
      ));
      await tester.pumpAndSettle();
      await captureScreen(tester, 'proof_appearance_default');

      // Draft 1: Theme Colour Swatch Blue
      await tester.tap(find.byKey(const Key('theme_color_swatch_blue')));
      await tester.pumpAndSettle();
      await captureScreen(tester, 'proof_pending_1_change');
      expect(find.text('1 change'), findsOneWidget);
      expect(find.text('Accent Style: Blue'), findsOneWidget);

      // Draft 2: Text Size Large
      await tester.tap(find.byKey(const Key('text_size_option_large')));
      await tester.pumpAndSettle();
      await captureScreen(tester, 'proof_pending_2_changes');
      expect(find.text('2 changes'), findsOneWidget);

      // Draft 3: UI Style Crisp
      await tester.tap(find.byKey(const Key('ui_style_crisp')));
      await tester.pumpAndSettle();
      await captureScreen(tester, 'proof_pending_3_changes');
      expect(find.text('3 changes'), findsOneWidget);

      // Open Review Changes Bottom Sheet
      await tester.tap(find.byKey(const Key('pending_changes_review_button')));
      await tester.pumpAndSettle();
      await captureScreen(tester, 'proof_review_sheet_diffs', find.byKey(const Key('review_sheet_boundary')));

      expect(find.text('Review Changes'), findsOneWidget);
      expect(find.text('Theme Colour'), findsOneWidget);
      expect(find.text('Text Size'), findsOneWidget);
      expect(find.text('UI Style (Corner Radius)'), findsOneWidget);

      // Tap Apply Changes in Bottom Sheet
      await tester.tap(find.byKey(const Key('review_sheet_apply_button')));
      await tester.pumpAndSettle();

      // Verify Persisted to SharedPreferences
      expect(prefs.getString(SettingsRepository.keyAccentColor), equals('blue'));
      expect(prefs.getDouble(SettingsRepository.keyTextScale), equals(1.15));
      expect(prefs.getString(SettingsRepository.keyShapeStyle), equals('crisp'));

      // 4. Test Discard Behavior
      await tester.tap(find.byKey(const Key('theme_color_swatch_pink')));
      await tester.pumpAndSettle();
      expect(find.text('1 change'), findsOneWidget);
      expect(find.text('Accent Style: Pink'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pending_changes_discard_button')));
      await tester.pumpAndSettle();
      // Reverted to previously applied Blue
      expect(find.text('Accent Style: Blue'), findsOneWidget);
      expect(find.text('1 change'), findsNothing);

      // 5. Language Screen and Hindi Greeting Crossfade
      await tester.pumpWidget(buildSettingsTestApp(
        prefs: prefs,
        child: const LanguageScreen(),
      ));
      await tester.pumpAndSettle();
      await captureScreen(tester, 'proof_language_english');
      expect(find.text('Hello'), findsOneWidget);

      // Switch to Hindi
      await tester.tap(find.byKey(const Key('language_row_hi')));
      await tester.pumpAndSettle();
      await captureScreen(tester, 'proof_language_hindi');
      expect(find.text('\u0928\u092e\u0938\u094d\u0924\u0947'), findsOneWidget);

      // 6. Notifications Screen
      await tester.pumpWidget(buildSettingsTestApp(
        prefs: prefs,
        child: const NotificationsScreen(),
      ));
      await tester.pumpAndSettle();
      await captureScreen(tester, 'proof_notifications_screen');
      expect(find.text('Your verification report is ready'), findsOneWidget);

      // 7. Privacy Screen
      await tester.pumpWidget(buildSettingsTestApp(
        prefs: prefs,
        child: const PrivacyScreen(),
      ));
      await tester.pumpAndSettle();
      await captureScreen(tester, 'proof_privacy_screen');
      expect(find.text('Export My Data'), findsOneWidget);
      expect(find.text('Clear Local Cache'), findsOneWidget);

      // 8. Security Screen
      await tester.pumpWidget(buildSettingsTestApp(
        prefs: prefs,
        child: const SecurityScreen(),
      ));
      await tester.pumpAndSettle();
      await captureScreen(tester, 'proof_security_screen');
      expect(find.text('Change Password'), findsOneWidget);
      expect(find.text('Sign Out'), findsOneWidget);
    });
  });
}
