# VERITAS — GitHub Launch & Recruiter Showcase Kit

---

## 1. GitHub Repository Description (< 350 characters)

> Evidence-backed AI verification platform (Flutter + FastAPI) with 4 live modules: AI response fact-checking, PDF/DOCX document auditing, screenshot OCR verification, and SSRF-hardened direct DOI/URL citation verification.

*(224 characters)*

---

## 2. Relevant GitHub Topics

`flutter`, `fastapi`, `python`, `ai-verification`, `fact-checking`, `rag`, `ocr`, `ssrf-protection`, `firebase`, `postgresql`, `render`, `mobile-app`

---

## 3. GitHub Launch Post

### Introducing VERITAS: Evidence-Backed Verification for AI Responses, Documents, Screenshots, and Citations

AI models generate fluent answers, but fluency is not accuracy. They fabricate citations, swap dates, and misstate numbers—and verifying those claims manually takes minutes per sentence.

I built **VERITAS** as a full-stack **Flutter + FastAPI** verification platform that decomposes text, documents, and screenshots into atomic claims, retrieves real external evidence, validates verbatim quotations character-for-character, and computes deterministic verdicts.

#### Four Working Verification Modules
1. **Verify AI Response** — Atomic claim extraction, multi-provider retrieval, stance classification, and strict verbatim quote verification.
2. **Verify Document (PDF / DOCX)** — Layout-aware extraction (`PyMuPDF`, `pdfplumber`, `pypdf`), ZIP-bomb/page guards, bibliography parsing, and claim-to-citation mapping.
3. **Screenshot Fact-Check** — On-server `RapidOCR` (ONNX) with EXIF normalization, decompression-bomb protection, and an editable OCR preview before verification.
4. **Direct Citation (DOI / URL)** — Multi-provider DOI resolution (Crossref, OpenAlex, PubMed, `doi.org`), SSRF-hardened HTTP retrieval (IPv4, IPv6, NAT64 `64:ff9b::/96`, DNS pinning, redirect-by-redirect validation), `lxml` main-content extraction, and temporal-aware passage selection.

*(Screenshots in [`docs/screenshots/`](screenshots/))*

#### Engineering Challenges Solved
- **SSRF & NAT64 Security**: Real-world mobile carrier / IPv6 networks use NAT64 (`64:ff9b::/96`). Blocking all IPv6 translation prefixes caused false positives on public sites, so I implemented RFC 6052 / RFC 8215 NAT64 IPv4 extraction + full prohibited-range validation with DNS pinning and TLS SNI preservation.
- **Temporal & Date Contradictions**: Keyword-overlap chunkers drop date-bearing paragraphs when a claim states the wrong year (e.g., `1972` vs. `1969`). Adding root-term matching and temporal lead/date-window boosting resolved this across arbitrary unseen documents without domain hardcoding.
- **Universal HTTP Status Handling**: Instead of treating all non-200 responses as generic failures, the retrieval layer inspects `202` async/polling responses, `204` empty bodies, `206` byte ranges, `304`, `400`, `401`/`403` bot challenges, `404`, `429` `Retry-After` backoff, and `5xx` controlled retries.
- **Verified Quality**: 369 backend `pytest` tests passing, `flutter analyze` clean, and 104 Flutter widget/integration tests passing.

Explore the repository, inspect the architecture in [`docs/ARCHITECTURE.md`](ARCHITECTURE.md), and contributions/issues are welcome!

Repository: `https://github.com/<your-username>/VERITAS`

---

## 4. LinkedIn Launch Post

I just wrapped up engineering **VERITAS** — an end-to-end **Flutter + FastAPI** verification platform built to fact-check AI responses, PDF/DOCX documents, screenshots, and direct DOI/URL citations with real evidence instead of blind LLM guesses.

What I built and validated:
- **4 Verification Pipelines**: AI Response claims, PDF/DOCX document auditing, RapidOCR screenshot fact-checking, and Direct DOI/URL citation verification.
- **Security-First Retrieval**: SSRF protection with IPv4/IPv6/NAT64 (`64:ff9b::/96`) validation, DNS pinning, redirect re-validation, decompression-bomb & ZIP-bomb guards, and strict verbatim quote verification.
- **Real Engineering Fixes**: Solved temporal passage-selection drops on date-contradicting claims, universal HTTP status handling (`202`/`206`/`404`/`429`/`5xx`/bot-challenge detection), and responsive Flutter UI layouts tested on a physical OnePlus Nord 5.
- **Automated Quality**: 369 backend `pytest` tests and 104 Flutter tests passing, plus Render + PostgreSQL + Firebase production readiness.

Repo: `https://github.com/<your-username>/VERITAS`

#Flutter #FastAPI #Python #SoftwareEngineering #AIEngineering #AppSec #BuildInPublic

---

## 5. Resume-Ready Project Description

**VERITAS — Evidence-Backed AI Verification Platform** *(Flutter, FastAPI, Python, PostgreSQL, Firebase)*
- Architected a 4-module verification system (AI responses, PDF/DOCX documents, OCR screenshots, and direct DOI/URL citations) with deterministic verdict scoring and strict verbatim quotation validation.
- Engineered an SSRF-hardened HTTP retrieval client featuring DNS pinning, redirect-by-redirect validation, RFC 6052/8215 NAT64 IPv4 extraction, connection pooling, and `202`/`206`/`429`/`5xx`/bot-challenge handling.
- Built multi-format document & OCR pipelines (`PyMuPDF`, `pdfplumber`, `pypdf`, `python-docx`, `RapidOCR`) guarded against ZIP bombs and decompression bombs, backed by **369 backend `pytest` tests** and **104 Flutter widget/integration tests**.

---

## 6. Interview Explanation (60-Second Pitch)

"VERITAS is a full-stack Flutter and FastAPI platform I built to solve hallucinated AI claims and unverified citations. Unlike wrappers that ask an LLM 'is this true?', VERITAS extracts atomic claims, retrieves real external sources via Crossref, OpenAlex, PubMed, and SSRF-safe web scraping, and requires an exact character-for-character verbatim quote from the retrieved source before marking a claim supported. Some of the hardest engineering problems were handling NAT64 IPv6 addresses safely in the SSRF validator, fixing temporal passage selection so conflicting dates aren't dropped in long documents, and making the Flutter UI responsive across narrow mobile screens."

---

## 7. Short Recruiter Introduction

Hi! I'm a Computer Science Engineering student and full-stack/AI engineer. My flagship project is **VERITAS**, a production-hardened Flutter + FastAPI verification platform with 4 live modules (AI response, PDF/DOCX, screenshot OCR, and direct DOI/URL verification), SSRF/NAT64 network security, and 470+ automated tests across Python and Flutter.
