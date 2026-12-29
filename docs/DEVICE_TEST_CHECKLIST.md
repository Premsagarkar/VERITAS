# VERITAS Physical & Virtual Device Test Checklist

This document outlines the end-to-end verification checklist for physical devices and Android Virtual Devices (AVD), covering all critical user flows, edge cases, offline handling, and security protections.

---

## Pre-Requisites
- Android Device / Emulator running Android 10+ (API 29+).
- VERITAS Flutter app installed (`flutter run --release` or installed APK).
- Backend running locally (`http://10.0.2.2:8000` for emulator or LAN IP for physical device) or deployed to Cloud Run.
- Firebase Emulators or real Firebase project configured.

---

## Device Test Matrix (18 Verification Scenarios)

### 1. User Registration & Auth Flow
- [ ] Launch app on fresh install -> verify Onboarding screens (1 to 4) appear.
- [ ] Complete onboarding -> redirected to Login / Register screen.
- [ ] Register with a valid email and password (minimum 8 characters with numbers and symbols).
- [ ] Verify password strength meter and validation feedback.
- [ ] Confirm redirection to Email Verification screen.

### 2. Email Verification Gate & Login
- [ ] Attempt to bypass verification gate -> verify user cannot access Dashboard until verified.
- [ ] Click "Resend Verification Email" -> verify cooldown timer (60s).
- [ ] Verify account -> sign in with credentials -> confirm successful token issuance.

### 3. Time-Based Dashboard & Action Hub
- [ ] Verify dynamic greeting changes based on local device time:
  - Morning (00:00 - 11:59): *"Good morning, [Name]"*
  - Afternoon (12:00 - 16:59): *"Good afternoon, [Name]"*
  - Evening (17:00 - 23:59): *"Good evening, [Name]"*
- [ ] Verify Action Hub displays enabled cards: *Verify Response*, *Verify Document*, *Verify Screenshot*, *Verify Citation*.
- [ ] Verify system readiness chip (*"SYSTEM READY"*).

### 4. Text Verification Happy Path
- [ ] Tap "Verify Response".
- [ ] Paste sample AI-generated text containing factual claims.
- [ ] Observe live character counter and limit enforcement (max 5,000 characters).
- [ ] Tap "Verify Response" button -> verify transition to live Progress Screen.

### 5. Live Progress Screen & Realtime Updates
- [ ] Verify stage updates in real time:
  - `QUEUED` (10%)
  - `PROCESSING` (25%)
  - `RETRIEVING_EVIDENCE` (50%)
  - `ANALYZING` (75%)
  - `COMPLETED` (100%)
- [ ] Verify animated indicator, current stage description, and elapsed timer.
- [ ] Verify automatic navigation to Result Screen upon completion.

### 6. Verification Results & Verdict Engine
- [ ] Confirm overall verdict banner:
  - `SUPPORTED` (Green)
  - `CONTRADICTED` (Red)
  - `UNSUPPORTED` (Amber)
- [ ] Verify Evidence Coverage percentage calculation ($0\% - 100\%$).
- [ ] Confirm Evidence Conflict Warning banner appears when contradictory sources are found.
- [ ] Expand individual claim cards to verify:
  - Atomic Claim text
  - Verdict chip with deterministic confidence score
  - One-line deterministic rationale
  - Cited evidence sources with source name, quality tier badge, and publication date.

### 7. External Citations & Outbound Link Handling
- [ ] Tap on a cited source URL -> verify safe opening in external browser or custom tab.
- [ ] Confirm malicious / private IP links (e.g. `http://127.0.0.1`, `http://169.254.169.254`) are stripped or blocked.

### 8. Verification History & Search / Filter
- [ ] Navigate to History tab.
- [ ] Verify list of past verifications renders with title, timestamp, and verdict chips.
- [ ] Search by keyword in the search bar -> verify instant filtering.
- [ ] Tap filter chips (*All*, *Supported*, *Contradicted*, *Unsupported*) -> verify list updates accurately.
- [ ] Test sort popup (*Newest First*, *Oldest First*, *Confidence High-Low*).

### 9. Pagination & Infinite Scroll
- [ ] Populate history with >20 verifications.
- [ ] Scroll to bottom of list -> verify loading spinner and automatic fetch of next cursor page.
- [ ] Pull-to-refresh -> verify list refreshes from server.

### 10. Saved Reports
- [ ] Tap bookmark icon on a verification card -> verify bookmark fills and toast appears.
- [ ] Navigate to "Saved Reports" -> verify item appears.
- [ ] Unsave the report -> verify immediate removal from Saved list.

### 11. Deletion & Optimistic UI Rollback
- [ ] Tap delete icon on a verification item.
- [ ] Confirm warning modal: *"Delete this verification? This action cannot be undone."*
- [ ] Tap "Delete" -> verify item is immediately removed from UI.
- [ ] Simulate network failure -> verify item is restored (optimistic rollback) with an error snackbar.

### 12. Report Exports (PDF, JSON, CSV)
- [ ] On Result Screen, tap Export menu.
- [ ] **PDF Export**: Tap "Download PDF Report" -> verify PDF generates with VERITAS header, claim tables, evidence references, and page numbers.
- [ ] Trigger Android native Share Sheet -> share PDF via email / Drive / file manager.
- [ ] **JSON Export**: Verify structured JSON payload.
- [ ] **CSV Export**: Verify formatted CSV with properly escaped formulas preventing CSV injection.

### 13. Document Verification Flow
- [ ] Tap "Verify Document".
- [ ] Select a `.pdf`, `.docx`, or `.txt` file using device file picker.
- [ ] Verify file size enforcement (max 10MB).
- [ ] Confirm upload progress and automatic background job creation.
- [ ] Verify extracted claims match document content.

### 14. Screenshot OCR Flow
- [ ] Tap "Verify Screenshot".
- [ ] Pick an image from gallery or take a photo with camera.
- [ ] Confirm Tesseract OCR extraction -> redirected to OCR Preview Screen.
- [ ] Edit extracted text and word counter -> tap "Verify" to launch verification.

### 15. Citation & DOI Verification
- [ ] Tap "Verify Citation".
- [ ] Enter a claim and a valid DOI (e.g. `10.1038/nature...`) or scholarly URL.
- [ ] Verify Crossref / PubMed resolution and stance comparison (`CITATION_SUPPORTS` / `CITATION_DOES_NOT_SUPPORT`).
- [ ] Test SSRF protection by submitting `http://192.168.1.1` -> verify rejection with a clear security message.

### 16. Push Notifications (FCM)
- [ ] Grant Android 13+ Notification Runtime Permission (`POST_NOTIFICATIONS`).
- [ ] Submit a long-running verification job and background the app.
- [ ] Verify push notification arrives upon job `COMPLETED` / `FAILED`.
- [ ] Tap notification -> verify app opens directly to the specific verification result screen.

### 17. Offline State & Caching
- [ ] Enable Airplane Mode / disable Wi-Fi and mobile data.
- [ ] Verify top Offline Banner appears: *"You are currently offline"*.
- [ ] Verify "Verify" submit buttons are safely disabled with an offline message.
- [ ] Open History -> verify previously cached items are viewable from local database.
- [ ] Re-enable network -> verify offline banner disappears and app re-syncs.

### 18. Theme Switching & UI Consistency
- [ ] Navigate to Settings.
- [ ] Toggle between **Light**, **Dark**, and **System Default** themes.
- [ ] Verify all screens (Dashboard, Verify, Progress, Result, History, Admin) respect theme tokens with high contrast and legible typography.
