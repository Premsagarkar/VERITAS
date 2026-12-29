import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/core/routing/app_router.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:veritas/features/settings/presentation/providers/settings_draft_provider.dart';
import 'package:veritas/l10n/app_localizations.dart';
import 'package:veritas/features/settings/presentation/providers/settings_provider.dart';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:veritas/firebase_options.dart';

void main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  SharedPreferences? sharedPreferences;
  Object? startupError;
  try {
    // Initialize SharedPreferences
    sharedPreferences = await SharedPreferences.getInstance();
    AppConstants.initFromPrefs(sharedPreferences);

    // Initialize Firebase with fallback for offline / mock testing
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      const bool useEmulator = bool.fromEnvironment('USE_FIREBASE_EMULATOR', defaultValue: false);
      if (useEmulator) {
        final host = defaultTargetPlatform == TargetPlatform.android ? '10.0.2.2' : 'localhost';
        try {
          await FirebaseAuth.instance.useAuthEmulator(host, 9099);
          FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
        } catch (e) {
          debugPrint("Firebase emulator connection notice: $e");
        }
      }
    } catch (e) {
      debugPrint("Firebase initialization skipped or failed in offline/demo mode: $e");
    }
  } catch (e) {
    startupError = e;
    debugPrint("Critical startup initialization error: $e");
  } finally {
    // Always remove native splash even if an initialization step throws
    FlutterNativeSplash.remove();
  }

  if (sharedPreferences == null) {
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'VERITAS startup failed: ${startupError ?? "Unable to initialize local storage."}',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const VeritasApp(),
    ),
  );
}

class VeritasApp extends ConsumerWidget {
  const VeritasApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final draftState = ref.watch(settingsDraftProvider);
    final lightTheme = ref.watch(activeLightThemeProvider);
    final darkTheme = ref.watch(activeDarkThemeProvider);
    final locale = ref.watch(activeLocaleProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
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
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
