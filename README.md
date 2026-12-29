# VERITAS — Evidence-Backed AI Verification Engine

**Evidence you can verify.**  
A full-stack **Flutter + FastAPI** verification platform that decomposes AI responses, PDF/DOCX documents, screenshots, and direct DOI/URL citations into atomic claims, retrieves real external evidence, validates verbatim quotations character-for-character, and computes deterministic verdicts.

![FastAPI](https://img.shields.io/badge/Backend-FastAPI%20%2B%20Python%203.11-009688?style=flat-square)
![Flutter](https://img.shields.io/badge/Mobile-Flutter%20%2B%20Riverpod-02569B?style=flat-square)
![Tests](https://img.shields.io/badge/Tests-369%20Pytest%20%7C%20104%20Flutter-2E7D32?style=flat-square)
![Security](https://img.shields.io/badge/Security-SSRF%20%2B%20NAT64%20%2B%20DNS%20Pinning-B71C1C?style=flat-square)

---

## Problem & Solution

**The Problem:** Large Language Models generate fluent text, but fluency is not accuracy. They fabricate citations, swap historical dates, and misstate numerical facts—and verifying those claims manually takes minutes per sentence.

**The VERITAS Solution:**
1. **Decompose** arbitrary text, documents, or OCR output into atomic, verifiable factual claims.
2. **Retrieve** real external evidence via scholarly APIs (Crossref, OpenAlex, PubMed, `doi.org`), web search, and an SSRF-hardened HTTP client.
3. **Validate** every supporting or contradicting claim against an **exact, character-for-character verbatim quote** present in the retrieved source.
4. **Score Deterministically** in Python—the LLM classifies single-passage stance, while deterministic rules compute final verdicts and confidence.

---

## Real Application Screenshots (OnePlus Nord 5)

All screenshots below were captured directly from the live VERITAS Android release build running on a physical **OnePlus Nord 5**:

| Dashboard | Verify AI Response | Live Pipeline Progress |
| :---: | :---: | :---: |
| <img src="docs/screenshots/01_dashboard.png" width="230" alt="VERITAS Dashboard"/> | <img src="docs/screenshots/02_verify_ai_response_input.png" width="230" alt="Verify AI Response"/> | <img src="docs/screenshots/02b_pipeline_progress.png" width="230" alt="Pipeline Progress"/> |

| AI Verdict Summary | Claim-by-Claim Breakdown | Verify Document (PDF/DOCX) |
| :---: | :---: | :---: |
| <img src="docs/screenshots/03_verify_ai_response_result.png" width="230" alt="AI Verdict Summary"/> | <img src="docs/screenshots/05_claim_by_claim_results.png" width="230" alt="Claim-by-Claim Results"/> | <img src="docs/screenshots/04_verify_document.png" width="230" alt="Verify Document"/> |

| Screenshot Fact-Check (OCR) | Direct Citation Inputs | Citation Supported (95%) |
| :---: | :---: | :---: |
| <img src="docs/screenshots/06_screenshot_fact_check.png" width="230" alt="Screenshot Fact-Check"/> | <img src="docs/screenshots/07_citation_inputs.png" width="230" alt="Direct Citation Inputs"/> | <img src="docs/screenshots/08_citation_supported.png" width="230" alt="Citation Supported"/> |

| Date Contradiction (1972 vs 1969) | Resource Not Found (HTTP 404) |
| :---: | :---: |
| <img src="docs/screenshots/09_citation_contradicted.png" width="230" alt="Citation Contradicted"/> | <img src="docs/screenshots/10_citation_not_found.png" width="230" alt="Citation Not Found"/> |

---

## Four Verification Modules

| Module | What It Does | Key Technologies |
| :--- | :--- | :--- |
| **1. Verify AI Response** | Splits multi-sentence responses into atomic claims, detects evidence conflicts, and scores corroboration | Gemini / OpenAI / Anthropic / Groq, Tavily, `LLMPassageComparator` |
| **2. Verify Document** | Extracts text & tables from PDF/DOCX/TXT, parses `[1]` / author-year / DOI bibliographies, maps claims to citations | `PyMuPDF`, `pdfplumber`, `pypdf`, `python-docx`, Tesseract fallback |
| **3. Screenshot Fact-Check** | Extracts text from PNG/JPG/WEBP screenshots with EXIF/rotation correction and lets users review before verifying | `RapidOCR` (ONNX Runtime), Pillow, 25 MP decompression-bomb guard |
| **4. Direct Citation (DOI/URL)** | Verifies a claim directly against a user-supplied DOI, URL, or passage with full SSRF & HTTP status handling | `httpx` pooled client, `lxml`, Crossref, OpenAlex, PubMed, `doi.org` |

---

## System Architecture

Detailed Mermaid diagrams for all pipelines (Overall, Flutter, FastAPI, Phase 1–4, and Render Deployment) are documented in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

```mermaid
flowchart LR
    Mobile["Flutter Android App"] -->|HTTPS + Firebase ID Token| API["FastAPI Backend (/api/v1)"]
    API --> P1["Phase 1: AI Response"]
    API --> P2["Phase 2: PDF / DOCX"]
    API --> P3["Phase 3: Screenshot OCR"]
    API --> P4["Phase 4: Direct DOI / URL"]
    P1 & P2 & P3 & P4 --> LLM["LLM Provider + Verbatim Quote Validator"]
    P4 --> Net["SSRF-Guarded HTTP Client + Crossref / OpenAlex / PubMed"]
    API --> DB["PostgreSQL / SQLite (SQLAlchemy + Alembic)"]
    API --> FS["Cloud Firestore"]
```

---

## Real Engineering Challenges Solved

- **NAT64 / IPv6 SSRF Without False Positives**: Mobile carrier and IPv6 networks translate public IPv4 destinations into NAT64 addresses (`64:ff9b::/96`). Instead of blocking all NAT64 traffic, VERITAS implements RFC 6052 / RFC 8215 embedded IPv4 extraction and validates the underlying IPv4 against all prohibited ranges, paired with DNS pinning and TLS SNI preservation.
- **Temporal & Date-Contradiction Retrieval**: Pure keyword-overlap chunkers drop date-bearing paragraphs when a claim states an incorrect year (e.g., `"1972"` vs. `"1969"`). VERITAS uses root-term matching and temporal lead/date-window boosting in `_select_relevant_passages()` so conflicting dates are preserved across arbitrary unseen documents.
- **Universal HTTP Status Handling**: Rather than treating every non-200 status as a generic failure, `fetch_url_detailed()` inspects `202` async/polling responses, `204` empty bodies, `206` byte ranges, `301–308` redirects, `304`, `400`, `401`/`403` bot challenges, `404`, `429` `Retry-After` backoff, and `5xx` controlled retries.
- **Parser & Upload Hardening**: Enforces magic-byte validation, 10–25 MB upload/body limits, a 50 MB DOCX ZIP-bomb guard, a 25 MP image decompression-bomb guard, and `pdfplumber` fallback when `pypdf` fails on complex PDFs.

---

## Security Implementation

- **SSRF & Network Safety**: Dynamic DNS resolution, IPv4/IPv6/NAT64 validation, mixed public/private DNS answer rejection, DNS pinning, and redirect-by-redirect re-validation.
- **Authentication & Authorization**: Firebase ID token verification with revocation checks in production (`mock-token-*` rejected when `ENV=production`) and strict owner-scoped Firestore/API queries.
- **HTTP Hardening**: `SecurityHeadersMiddleware` (`X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`, `Strict-Transport-Security` in production), SlowAPI rate limiting, and `RequestSizeLimitMiddleware`.
- **No Bypassing**: Bot challenges (`BOT_CHALLENGE`), paywalls (`PAYWALLED`), and login gates (`AUTHENTICATION_REQUIRED`) are reported honestly without bypassing protections.

See [`SECURITY.md`](SECURITY.md) for vulnerability reporting and security design details.

---

## Verified Test Results

| Suite | Command | Result |
| :--- | :--- | :--- |
| **Backend (`pytest`)** | `PYTHONPATH=. python -m pytest backend/tests -q` | **369 passed** (Phases 1–4, security, production readiness) |
| **Flutter Static Analysis** | `flutter analyze --no-pub` | **No issues found** |
| **Flutter Unit & Widget Tests** | `flutter test --no-pub` | **104 passed** (including `360x720` & `720x900` responsive UI tests) |

---

## Local Installation & Running

### 1. Backend (FastAPI)
```powershell
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r backend/requirements.txt
Copy-Item .env.example .env
# Configure GEMINI_API_KEY / LLM_PROVIDER in .env
$env:PYTHONPATH="."
python -m alembic upgrade head
python -m uvicorn backend.app.main:app --host 0.0.0.0 --port 8000
```

### 2. Mobile App (Flutter + USB `adb reverse`)
```powershell
flutter pub get
adb reverse tcp:8000 tcp:8000
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

---

## API Documentation

Interactive OpenAPI/Swagger documentation is available in development mode at `/api/v1/docs` (disabled automatically when `ENV=production`):
- `GET /health` & `GET /ready` — Liveness and database readiness probes
- `POST /api/v1/verifications` — Phase 1 AI response verification
- `POST /api/v1/documents/upload` — Phase 2 PDF/DOCX/TXT verification
- `POST /api/v1/documents/ocr-preview` — Phase 3 screenshot OCR extraction
- `POST /api/v1/citations/verify` — Phase 4 direct DOI/URL verification
- `GET /api/v1/reports/{id}/export` — PDF, JSON, and CSV exports

---

## Production Deployment (GitHub + Render + Standalone APK)

1. Push repository to GitHub (`.gitignore` excludes `.env`, `*.db`, `*serviceAccountKey*.json`, keystores, and logs).
2. Create a Render Blueprint from [`render.yaml`](render.yaml):
   - **Build Command**: `pip install -r backend/requirements.txt`
   - **Start Command**: `PYTHONPATH=. python -m alembic upgrade head && PYTHONPATH=. python -m uvicorn backend.app.main:app --host 0.0.0.0 --port $PORT`
   - **Health Check**: `/health`
3. Set required Render environment variables: `ENV=production`, `DATABASE_URL`, `LLM_PROVIDER=gemini`, `GEMINI_API_KEY`, `GEMINI_MODEL=gemini-2.5-flash`, `FIREBASE_PROJECT_ID`, `FIREBASE_CREDENTIALS_JSON`, and `CORS_ORIGINS`.
4. Build the standalone production Android APK:
   ```powershell
   flutter build apk --release --dart-define=API_BASE_URL=https://<your-render-service>.onrender.com
   ```

---

## Known Limitations & Roadmap

- **Known Limitations**: Sites requiring interactive JavaScript execution or enforcing strict WAF/CAPTCHA policies return `JS_REQUIRED` / `BOT_CHALLENGE` / `ACCESS_DENIED` rather than bypassing protections; Render free-tier web services spin down after inactivity.
- **Roadmap**: Live cloud deployment verification over mobile data, automated CI coverage badges, and batch multi-citation comparison.

---

## Contributing & License

Contributions are welcome—see [`CONTRIBUTING.md`](CONTRIBUTING.md).  
VERITAS is developed as a Computer Science Engineering portfolio project.
