# VERITAS — Repair Report

**Project Path:** `C:\Users\Prem.C.Sagarkar\Desktop\VERITAS`  
**Audit & Repair Date:** 2026-12-26

---

## Executive Summary

A full-stack inspection, repair, security hardening, and live end-to-end verification was performed across the FastAPI backend, LLM & evidence providers, deterministic verification engine, Flutter client, and Firestore security rules.

| Area | Status | Notes |
| :--- | :--- | :--- |
| Backend compilation, dependencies & unit/API tests | **PASS** | `compileall`, `pip check`, `140 passed` (`pytest`) |
| Flutter static analysis, tests & APK build | **PASS** | `No issues found!`, `101 passed`, `app-debug.apk` built |
| Live FastAPI E2E pipeline (port `8010`) | **PASS** | Health, OpenAPI, verification, job polling, exports, doc upload, IDOR check |
| Gemini LLM live connectivity | **PASS** | `gemini-2.5-flash` via OpenAI-compatible endpoint |
| OpenAI LLM live connectivity | **FAIL** | Configured key returned `401 expired_secret_key` |
| Anthropic & Groq LLM providers | **NOT TESTED** | Keys not configured in `backend/.env` |
| Evidence providers (Wikipedia, OpenAlex, Crossref, PubMed, Tavily) | **PASS** | All 5 returned real results on live queries |

---

## Root Causes Found & Fixes Implemented

### 1. Platform-Aware API Base URL (`lib/core/constants/app_constants.dart`)
- **Root Cause:** `AppConstants.apiBaseUrl` previously defaulted to `http://10.0.2.2:8000` on all platforms, which fails on Flutter Web and Windows desktop unless `--dart-define=API_BASE_URL=...` is manually passed.
- **Fix:** Updated `AppConstants.apiBaseUrl` to honor `API_BASE_URL` when provided, default to `http://10.0.2.2:8000` on Android (`!kIsWeb && defaultTargetPlatform == TargetPlatform.android`), and default to `http://127.0.0.1:8000` on Web/Desktop.
- **Status:** **PASS** (verified by `flutter analyze`, `flutter test`, and `flutter build apk --debug`).

### 2. Firestore Security Rules — Server-Controlled Verdict Fields (`firestore.rules`)
- **Root Cause:** `verifications/{verificationId}` allowed owner updates without blocking modifications to server-controlled verdict/status fields, and `claims/{claimId}` / `sources/{sourceId}` allowed client `write` access.
- **Fix:** Restricted `verifications/{verificationId}` owner updates so `status`, `verdict`, `overallVerdict`, `overallConfidence`, `confidence`, `claimCount`, `supportedCount`, `contradictedCount`, `unsupportedCount`, `evidenceCoverage`, `conflict`, `temporal`, `ownerId`, and `userId` cannot be modified by non-admin clients; set `allow write: if false;` on `claims` and `sources` subcollections.
- **Status:** **WARNING** (rules updated and reviewed; live Firebase Emulator Suite deployment/rules unit test was not executed).

### 3. Flutter Test Warning — Settings Language Row Hit Test (`test/features/settings/settings_proof_render_test.dart`)
- **Root Cause:** Step 4 opened a `showModalBottomSheet` on `AppearanceScreen`, and Step 5 pumped `LanguageScreen` into the same `MaterialApp` without a distinct key or dismissing the modal route, leaving a `ModalBarrier` active and causing `tester.tap(find.byKey(const Key('language_row_hi')))` to emit a hit-test warning.
- **Fix:** Added `key: ValueKey(child.runtimeType)` to `MaterialApp` in `buildProofApp` and `tester.ensureVisible(hiRow)` before tapping.
- **Status:** **PASS** (`settings_proof_render_test.dart` and full `flutter test` run cleanly with zero hit-test warnings).

### 4. Flutter Test Warning — Firebase Initialization in Smoke Test (`test/widget_test.dart`)
- **Root Cause:** `test/widget_test.dart` called `createTestWidget(prefs: prefs)` without an `authRepo` override, causing `authRepositoryProvider` to instantiate `FirebaseAuthRepository` against an uninitialized Firebase app.
- **Fix:** Passed `authRepo: MockAuthRepository()` in `test/widget_test.dart`.
- **Status:** **PASS** (zero Firebase `[core/no-app]` warnings in `flutter test`).

### 5. Documentation Accuracy (`README.md`)
- **Root Cause:** `README.md` listed a non-existent `demo/` directory and lacked Web/physical-device `--dart-define=API_BASE_URL` run instructions, verdict aggregation summary, and `/api/v1` endpoint summary.
- **Fix:** Updated `README.md` to match the actual repository layout and commands.
- **Status:** **PASS**.

---

## Remaining Warnings / External Dependencies

- **OpenAI API Key (`backend/.env`):** Live test failed with `HTTP 401 (expired_secret_key)`. Replace `OPENAI_API_KEY` if you switch `LLM_PROVIDER=openai`.
- **Anthropic & Groq:** Not configured in `backend/.env`; optional while `LLM_PROVIDER=gemini` is active.
- **Android Emulator on Host:** `Pixel_7` on this 15.7 GB RAM Windows host with AMD Radeon integrated GPU (`Error: -2` on `host` OpenGL) relies on software rendering (`swiftshader_indirect`) and can close under memory pressure; Flutter Web (`chrome`) or a physical Android device via USB is recommended for extended sessions.
