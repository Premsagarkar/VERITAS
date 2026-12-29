# VERITAS System Architecture

This document describes the implemented architecture of **VERITAS** across its Flutter mobile client, FastAPI backend, four verification engines, security controls, and Render production deployment topology.

---

## 1. Overall Application Architecture

```mermaid
flowchart LR
    User["Android / Flutter Client (OnePlus Nord 5)"] -->|HTTPS + Firebase Bearer Token| API["FastAPI Backend (/api/v1)"]
    API --> Auth["Firebase Admin Auth & Rate Limiter"]
    API --> P1["Phase 1: AI Response Verification"]
    API --> P2["Phase 2: Document Verification (PDF/DOCX)"]
    API --> P3["Phase 3: Screenshot Fact-Check (OCR)"]
    API --> P4["Phase 4: Direct Citation (DOI/URL)"]
    P1 & P2 & P3 & P4 --> LLM["LLM Provider (Gemini / OpenAI / Anthropic / Groq)"]
    P1 & P2 --> Web["Evidence Retrieval (Tavily / Scholarly APIs)"]
    P4 --> Cit["SSRF-Guarded HTTP Client + Crossref / OpenAlex / PubMed"]
    API --> DB["SQLAlchemy (PostgreSQL / SQLite)"]
    API --> FS["Cloud Firestore (Reports, Claims, Sources)"]
```

---

## 2. Flutter Mobile Architecture

```mermaid
flowchart TD
    Main["main.dart (Firebase Init + AppConstants.initFromPrefs)"] --> Router["GoRouter Navigation"]
    Router --> Dash["DashboardScreen (Carousel + Stats + History)"]
    Router --> V1["VerifyScreen (Phase 1 AI Response)"]
    Router --> V2["DocumentUploadScreen (Phase 2 PDF/DOCX)"]
    Router --> V3["OcrPreviewScreen (Phase 3 Screenshot OCR)"]
    Router --> V4["CitationVerifyScreen (Phase 4 Direct DOI/URL)"]
    V1 & V2 & V3 & V4 --> Repo["VerificationRepository (Riverpod)"]
    Repo --> Dio["DioClient (Firebase ID Token Interceptor + Base URL Guard)"]
    Dio -->|HTTP/HTTPS| Backend["VERITAS FastAPI"]
```

---

## 3. FastAPI Backend Architecture

```mermaid
flowchart TD
    Req["Incoming HTTP Request"] --> Mw1["RequestContextMiddleware (X-Request-ID + Structured JSON Logs)"]
    Mw1 --> Mw2["SecurityHeadersMiddleware (CSP/HSTS/NoSniff/DenyFrame)"]
    Mw2 --> Mw3["RequestSizeLimitMiddleware (25 MB Guard)"]
    Mw3 --> CORS["CORSMiddleware + SlowAPI Limiter"]
    CORS --> Routers["API v1 Routers"]
    Routers --> H["/health & /ready"]
    Routers --> Ver["/api/v1/verifications"]
    Routers --> Doc["/api/v1/documents"]
    Routers --> Cit["/api/v1/citations/verify"]
    Routers --> Rep["/api/v1/reports (PDF / JSON / CSV)"]
```

---

## 4. Claim Verification Pipeline (Phase 1)

```mermaid
flowchart LR
    Input["User Claim / AI Response"] --> Extract["ClaimExtractor (Atomic Claims)"]
    Extract --> Resolve["EntityResolver & QueryBuilder"]
    Resolve --> Retrieve["Multi-Provider Retrieval"]
    Retrieve --> Compare["LLMPassageComparator (Stance + Verbatim Quote)"]
    Compare --> QuoteVal["Strict Normalized Substring Validator"]
    QuoteVal --> Verdict["Deterministic Verdict & Confidence Engine"]
    Verdict --> Out["Structured VerificationReport + Persistence"]
```

---

## 5. Evidence Retrieval & Citation Validation (Phase 4)

```mermaid
flowchart TD
    In["Claim + DOI / URL / Citation"] --> Branch{"Input Type?"}
    Branch -->|DOI| DOI["resolve_doi_metadata (Crossref -> OpenAlex -> PubMed -> doi.org)"]
    Branch -->|URL| SSRF["SSRF Guard (IPv4, IPv6, NAT64 64:ff9b::/96, DNS Pinning, Redirect Validation)"]
    SSRF --> HTTP["Pooled httpx.AsyncClient (200/202/204/206/3xx/304/400/401/403/404/429/5xx)"]
    HTTP --> Parse["HTML (lxml + JSON-LD/Meta) | PDF (pypdf -> pdfplumber) | Text/JSON"]
    DOI & Parse --> Select["_select_relevant_passages (Keyword + Root + Temporal Lead/Date Boost)"]
    Select --> Cmp["LLMPassageComparator + Verbatim Quote Check"]
    Cmp --> Map["detailedStatus (CITATION_SUPPORTS | CITATION_CONTRADICTS | CITATION_DOES_NOT_SUPPORT | BOT_CHALLENGE | METADATA_ONLY | RESOURCE_NOT_FOUND | SSRF_BLOCKED)"]
```

---

## 6. PDF & DOCX Document Processing (Phase 2)

```mermaid
flowchart LR
    Upload["Uploaded PDF / DOCX (<= 10 MB)"] --> Sig["Magic-Byte & ZIP-Bomb Validation (<= 50 MB uncompressed)"]
    Sig -->|PDF| PDF["PyMuPDF / pdfplumber / pypdf + Tesseract OCR Fallback"]
    Sig -->|DOCX| DOCX["python-docx Paragraphs & Tables"]
    PDF & DOCX --> Bib["Bibliography & Inline Citation Parser ([1], Author-Year, DOI)"]
    Bib --> Map["Claim-to-Citation Mapper + Independent Verification"]
    Map --> Res["Claim-by-Claim & Citation Status Report"]
```

---

## 7. Screenshot OCR Processing (Phase 3)

```mermaid
flowchart LR
    Img["Uploaded PNG / JPG / WEBP (<= 10 MB)"] --> Guard["Magic-Byte + Decompression Bomb Guard (<= 25 MP)"]
    Guard --> Prep["EXIF Orientation + Contrast / Upscaling"]
    Prep --> OCR["RapidOCR (ONNX Runtime) + Rotation Fallback"]
    OCR --> Preview["Editable OCR Preview Screen"]
    Preview --> Verify["Phase 1 Claim Extraction & Verification Pipeline"]
```

---

## 8. Production Deployment Architecture

```mermaid
flowchart LR
    Git["GitHub Repository"] -->|Blueprint Auto-Deploy| Render["Render Web Service (Uvicorn + FastAPI on $PORT)"]
    Render -->|SQLAlchemy Pool| PG["Managed PostgreSQL (veritas-db)"]
    Render -->|Service Account JSON Env| Firebase["Firebase Auth & Cloud Firestore"]
    Render -->|HTTPS API| Gemini["Gemini API & External Retrieval"]
    Phone["Standalone Android APK (--dart-define=API_BASE_URL=https://...)"] -->|Mobile Data / Wi-Fi HTTPS| Render
```
