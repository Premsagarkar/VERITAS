# VERITAS — Test Results

**Execution Date:** 2026-12-26

---

## 1. Automated Backend Checks

| Command | Result | Details |
| :--- | :--- | :--- |
| `python -m compileall -q backend/app` | **PASS** | Exit code `0` |
| `python -m pip check` | **PASS** | `No broken requirements found.` |
| `python -m pytest backend/tests -q` | **PASS** | `140 passed in 5.23s` |

---

## 2. Automated Flutter Checks

| Command | Result | Details |
| :--- | :--- | :--- |
| `flutter analyze --no-pub` | **PASS** | `No issues found! (ran in 41.0s)` |
| `flutter test --no-pub` (`NO_PROXY=127.0.0.1,localhost`) | **PASS** | `101 passed`, `All tests passed!` (0 hit-test or Firebase init warnings) |
| `flutter build apk --debug --no-pub` | **PASS** | `Built build\app\outputs\flutter-apk\app-debug.apk` (`19.4s`) |

---

## 3. Live Provider Connectivity Checks

| Provider | Status | Observed Output |
| :--- | :--- | :--- |
| Google Gemini (`gemini-2.5-flash`) | **PASS** | Returned `'OK'` |
| OpenAI (`gpt-4o-mini`) | **FAIL** | `401 - Your API key has expired (expired_secret_key)` |
| Anthropic (`claude-3-5-sonnet-20241022`) | **NOT TESTED** | `ANTHROPIC_API_KEY` not configured |
| Groq (`llama-3.3-70b-versatile`) | **NOT TESTED** | `GROQ_API_KEY` not configured |
| Wikipedia (`WikipediaProvider`) | **PASS** | `2 results` for `"Water boils at 100 degrees Celsius"` |
| OpenAlex (`OpenAlexProvider`) | **PASS** | `2 results` |
| Crossref (`CrossrefProvider`) | **PASS** | `2 results` |
| PubMed (`PubMedProvider`) | **PASS** | `0 results` for boiling-point query; `2 results` for `"aspirin myocardial infarction"` |
| Tavily Web Search (`WebSearchProvider`) | **PASS** | `2 results` |

---

## 4. Live End-to-End API Verification (`127.0.0.1:8010`)

Executed against live `uvicorn backend.app.main:app --host 127.0.0.1 --port 8010` with real Gemini LLM + real evidence retrieval:

| Check | Status | Observed Result |
| :--- | :--- | :--- |
| `GET /health` | **PASS** | `200`, `{"status": "healthy", "environment": "dev", "version": "1.0.0"}` |
| `GET /api/v1/openapi.json` | **PASS** | `200`, `26 paths` registered |
| Unauthenticated `GET /api/v1/verifications` | **PASS** | `401` |
| `POST /api/v1/verifications` (`"Water boils at 100°C at sea level."`) | **PASS** | `202` with `verificationId` and `jobId` |
| `GET /api/v1/jobs/{jobId}` | **PASS** | Reached `COMPLETED`, stage `COMPLETED`, progress `100.0` |
| `GET /api/v1/verifications/{id}` | **PASS** | `200`, `claims=1`, `supported=1` |
| Cross-user IDOR check (`GET /api/v1/verifications/{id}` as user 2) | **PASS** | `404` |
| `GET /api/v1/reports/{id}/pdf` | **PASS** | `200`, valid PDF header `b'%PDF-'` |
| `GET /api/v1/reports/{id}/json` | **PASS** | `200` |
| `GET /api/v1/reports/{id}/csv` | **PASS** | `200`, `3101 chars` |
| `POST /api/v1/documents` (`.txt` upload) | **PASS** | `202` |
