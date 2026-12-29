import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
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

import '../../helpers/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget buildTestSettingsApp({
    required SharedPreferences prefs,
    required Widget child,
  }) {
    return ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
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
            home: child,
          );
        },
      ),
    );
  }

  group('Settings Experience & Draft-Apply-Discard Suite', () {
    testWidgets('SettingsScreen renders grouped rows with UPPERCASE section headers',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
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

      // Top Header & Hero Toggle Card
      expect(find.text('Settings'), findsOneWidget);
      expect(find.byKey(const Key('theme_dark_radio')), findsOneWidget);
      expect(find.text('Dark Theme'), findsOneWidget);

      // Section Headers in UPPERCASE
      expect(find.text('PERSONALIZATION'), findsOneWidget);
      expect(find.text('ALERTS'), findsOneWidget);
      expect(find.text('PRIVACY & SECURITY'), findsOneWidget);

      // Grouped Rows
      expect(find.byKey(const Key('settings_appearance_tile')), findsOneWidget);
      expect(find.byKey(const Key('settings_language_tile')), findsOneWidget);
      expect(find.byKey(const Key('settings_notifications_tile')), findsOneWidget);
      expect(find.byKey(const Key('settings_privacy_tile')), findsOneWidget);
      expect(find.byKey(const Key('settings_security_tile')), findsOneWidget);
    });

    testWidgets('AppearanceScreen drafts changes, previews live, and shows PendingChangesBar',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(buildTestSettingsApp(
        prefs: prefs,
        child: const AppearanceScreen(),
      ));
      await tester.pumpAndSettle();

      // Live Preview claim card
      expect(find.text('PREVIEW'), findsOneWidget);
      expect(find.text('SUPPORTED \u00b7 94%'), findsOneWidget);

      // 1 change: Swatch Blue
      await tester.tap(find.byKey(const Key('theme_color_swatch_blue')));
      await tester.pumpAndSettle();
      expect(find.text('1 change'), findsOneWidget);
      expect(find.text('Accent Style: Blue'), findsOneWidget);

      // 2 changes: Text Size Large
      await tester.tap(find.byKey(const Key('text_size_option_large')));
      await tester.pumpAndSettle();
      expect(find.text('2 changes'), findsOneWidget);

      // 3 changes: UI Style Crisp
      await tester.tap(find.byKey(const Key('ui_style_crisp')));
      await tester.pumpAndSettle();
      expect(find.text('3 changes'), findsOneWidget);

      // Discard reverts back
      await tester.tap(find.byKey(const Key('pending_changes_discard_button')));
      await tester.pumpAndSettle();

      // Discarded: pending count is 0, Accent Style resets to Violet
      expect(find.text('Accent Style: Violet'), findsOneWidget);
      expect(find.text('3 changes'), findsNothing);
    });

    testWidgets('ReviewChangesBottomSheet reviews differences and applies to persistence',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(buildTestSettingsApp(
        prefs: prefs,
        child: const AppearanceScreen(),
      ));
      await tester.pumpAndSettle();

      // Select Green swatch and Soft shape
      await tester.tap(find.byKey(const Key('theme_color_swatch_green')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ui_style_soft')));
      await tester.pumpAndSettle();

      expect(find.text('2 changes'), findsOneWidget);

      // Tap Review
      await tester.tap(find.byKey(const Key('pending_changes_review_button')));
      await tester.pumpAndSettle();

      // Verify BottomSheet Content
      expect(find.text('Review Changes'), findsOneWidget);
      expect(find.text('Theme Colour'), findsOneWidget);
      expect(find.text('UI Style (Corner Radius)'), findsOneWidget);

      // Tap Apply
      await tester.tap(find.byKey(const Key('review_sheet_apply_button')));
      await tester.pumpAndSettle();

      // Verify Persisted to SharedPreferences
      expect(prefs.getString(SettingsRepository.keyAccentColor), equals('green'));
      expect(prefs.getString(SettingsRepository.keyShapeStyle), equals('soft'));
    });

    testWidgets('LanguageScreen crossfades preview greeting when language changes',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(buildTestSettingsApp(
        prefs: prefs,
        child: const LanguageScreen(),
      ));
      await tester.pumpAndSettle();

      // Default English greeting
      expect(find.text('Hello'), findsOneWidget);

      // Tap Hindi row
      await tester.tap(find.byKey(const Key('language_row_hi')));
      await tester.pumpAndSettle();

      // Greeting crossfades to Hindi
      expect(find.text('\u0928\u092e\u0938\u094d\u0924\u0947'), findsOneWidget);
      expect(find.text('1 change'), findsOneWidget);
    });

    testWidgets('NotificationsScreen displays preview banner and handles toggles',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(buildTestSettingsApp(
        prefs: prefs,
        child: const NotificationsScreen(),
      ));
      await tester.pumpAndSettle();

      expect(find.text('NOTIFICATION BANNER PREVIEW'), findsOneWidget);
      expect(find.text('Your verification report is ready'), findsOneWidget);

      // Toggle Push Notifications Master Switch
      await tester.tap(find.byKey(const Key('notification_push_master_switch')));
      await tester.pumpAndSettle();

      expect(find.text('1 change'), findsOneWidget);
    });

    testWidgets('PrivacyScreen and SecurityScreen render cleanly without errors',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final mockAuth = MockAuthRepository(
        initialUser: const AuthUser(id: 'u1', email: 'alex@veritas.ai', isEmailVerified: true),
      );

      // Privacy Screen
      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
        child: const MaterialApp(home: PrivacyScreen()),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Privacy & Data'), findsOneWidget);
      expect(find.text('Export My Data'), findsOneWidget);
      expect(find.text('Clear Local Cache'), findsOneWidget);
      expect(find.text('Delete Account & Purge Data'), findsOneWidget);

      // Security Screen
      await tester.pumpWidget(createTestWidget(
        prefs: prefs,
        authRepo: mockAuth,
        child: const MaterialApp(home: SecurityScreen()),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Security & Account'), findsOneWidget);
      expect(find.text('Change Password'), findsOneWidget);
      expect(find.text('Sign Out'), findsOneWidget);
      expect(find.text('alex@veritas.ai'), findsOneWidget);
      expect(find.text('VERIFIED'), findsOneWidget);
    });
  });
}
