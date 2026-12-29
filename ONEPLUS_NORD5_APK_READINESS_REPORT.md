# VERITAS — OnePlus Nord 5 APK Readiness Report

**Project:** VERITAS — Evidence-Based Verification of AI-Generated Responses Using Claim-Level Analysis  
**Target Device:** OnePlus Nord 5 (`arm64-v8a`, Android 15 / OxygenOS)  
**Application ID:** `com.veritas.app.veritas`  
**App Label:** `VERITAS`  
**Date:** 2026-12-26

---

## 1. Files Changed and Why

1. **`android/app/src/main/AndroidManifest.xml`**
   - Updated `android:label="veritas"` → `android:label="VERITAS"`.
   - Added `<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>` alongside `INTERNET` for `connectivity_plus` Wi-Fi / mobile-data checks.
   - Attached `android:networkSecurityConfig="@xml/network_security_config"`.
2. **`android/app/src/main/res/xml/network_security_config.xml`** *(new)*
   - Enforces HTTPS (`cleartextTrafficPermitted="false"`) by default in release builds, while permitting cleartext HTTP exclusively on `127.0.0.1` and `localhost` so `adb reverse` local testing works on release APKs without opening arbitrary cleartext traffic.
3. **`android/key.properties.example`** *(new)*
   - Safe template for local release keystore signing (`android/key.properties` and `*.jks` remain excluded by `.gitignore`).
4. **`android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java`** *(regenerated)*
   - Removed stale `dev.flutter.plugins.integration_test.IntegrationTestPlugin` reference left behind from debug/test runs so `assembleRelease` compiles cleanly.

---

## 2. OnePlus Nord 5 Compatibility & Stability Checks

- **ABI & Native Libraries:** `app-release.apk` packages `lib/arm64-v8a/libapp.so` (`8,455,048` bytes) and `lib/arm64-v8a/libflutter.so` (`11,747,864` bytes).
- **Display Cutout & Insets:** `android/app/src/main/res/values-v31/styles.xml` sets `android:windowLayoutInDisplayCutoutMode` to `shortEdges` and configures the Android 12+ splash screen (`#0A192F`, `@drawable/android12splash`).
- **Splash & Startup:** `lib/main.dart` calls `FlutterNativeSplash.preserve`, initializes `SharedPreferences` and `Firebase.initializeApp`, and calls `FlutterNativeSplash.remove()` before `runApp`.
- **`Could not prepare isolate` / `Could not create root isolate` Log Investigation:** Observed only in debug APK cold-launch (`flutter_tools`/VM service isolate warmup before entrypoint binding, followed 0.37s later by Dart VM service startup and normal app execution). Release builds bundle AOT-compiled `libapp.so` and do not use the debug VM service warmup path.
- **Release Signing Status:** Because `android/key.properties` is not present locally, `android/app/build.gradle.kts` currently signs `app-release.apk` with the debug signing config. Copy `android/key.properties.example` to `android/key.properties` and point it to your local `.jks` keystore before Play Store / public distribution.

---

## 3. Automated Test Results

| Check | Result | Details |
| :--- | :--- | :--- |
| `flutter pub get` | **PASS** | Dependencies resolved |
| `flutter analyze --no-pub` | **PASS** | `No issues found! (ran in 106.1s)` |
| `flutter test --no-pub` (`NO_PROXY=127.0.0.1,localhost`) | **PASS** | `101 passed`, `All tests passed!` |
| `python -m pytest backend/tests -q` | **PASS** | `140 passed in 9.32s` |

---

## 4. Build Results & Packaged Assets

| Artifact | Status | Size | Path |
| :--- | :--- | :--- | :--- |
| Debug APK | **PASS** | `219,839,079` bytes (~209.7 MB) | `build/app/outputs/flutter-apk/app-debug.apk` |
| Release APK | **PASS** | `68,658,626` bytes (65.5 MB) | `build/app/outputs/flutter-apk/app-release.apk` |

**Verified inside `app-release.apk`:**
- `lib/arm64-v8a/libapp.so`, `lib/arm64-v8a/libflutter.so`
- `assets/flutter_assets/assets/branding/*` (`app_icon.png`, `splash_logo.png`, `veritas_logo.svg`, etc.)
- `assets/flutter_assets/assets/fonts/Nunito.ttf`, `Nunito-Italic.ttf`
- `assets/flutter_assets/fonts/MaterialIcons-Regular.otf`, `CupertinoIcons.ttf`
- `assets/flutter_assets/shaders/ink_sparkle.frag`, `stretch_effect.frag`

---

## 5. Backend URL Configuration for Physical OnePlus Nord 5

`AppConstants.apiBaseUrl` defaults to `http://10.0.2.2:8000` on Android, which **only works on the Android Emulator**, not on a physical OnePlus Nord 5.

Choose one of these when building/running for OnePlus Nord 5:

1. **USB Testing with `adb reverse` (Works with the built `app-release.apk` if built with `127.0.0.1:8010`):**
   ```powershell
   adb reverse tcp:8010 tcp:8010
   flutter build apk --release --dart-define=API_BASE_URL=http://127.0.0.1:8010
   ```
2. **Production / Remote HTTPS Server (Recommended for Wi-Fi & Mobile Data):**
   ```powershell
   flutter build apk --release --dart-define=API_BASE_URL=https://your-backend-domain.example
   ```
3. **Local Wi-Fi LAN Testing (Debug APK only, since release blocks non-localhost HTTP):**
   ```powershell
   flutter run --dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:8010
   ```

---

## 6. Firebase & Backend Status

- **Firebase:** Configured via `lib/firebase_options.dart`, `android/app/google-services.json`, and `backend/serviceAccountKey.json`. Verified `FirebaseApp initialization successful` on Android 15 emulator and Firebase Admin SDK initialization in FastAPI.
- **Backend:** FastAPI verified live on port `8010` (`GET /health`, `POST /api/v1/verifications`, `GET /api/v1/reports/{id}/pdf|json|csv`, Gemini + Wikipedia/OpenAlex/Crossref/PubMed/Tavily).

---

## 7. Known Issues & Unverified Physical-Device Steps

- **Physical OnePlus Nord 5 Not Connected:** `adb devices -l` showed no attached physical device during this session.
- **Not Yet Verified on Physical OnePlus Nord 5 Hardware:**
  - Actual APK installation (`adb install build/app/outputs/flutter-apk/app-release.apk`) and first launch on OnePlus Nord 5
  - OxygenOS status bar / punch-hole cutout / edge-to-edge gesture navigation visual check
  - Interactive login/logout, Firebase Auth, live verification request, history, export/share sheet, background/resume, and Wi-Fi ↔ 5G handoff on the physical phone
- **Release Signing:** Currently uses debug signing fallback until `android/key.properties` + release `.jks` keystore are added locally.
