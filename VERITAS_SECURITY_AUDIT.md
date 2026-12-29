# VERITAS — Security Audit

**Audit Date:** 2026-12-26

---

## Security Controls Verified

| Control | Status | Details |
| :--- | :--- | :--- |
| Authentication Enforcement | **PASS** | Protected `/api/v1` endpoints require Bearer token; unauthenticated `GET /api/v1/verifications` returned `401`. |
| IDOR / Ownership Isolation | **PASS** | Cross-user `GET /api/v1/verifications/{id}` returned `404`; Firestore rules also scope reads to `ownerId`/`userId` or `isAdmin()`. |
| Firestore Verdict Field Immutability | **PASS** | Updated `firestore.rules` to block client updates to `status`, `verdict`, `overallVerdict`, `overallConfidence`, `confidence`, counts, and ownership fields, and disabled client writes on `claims` and `sources` subcollections. *(Not tested against Firebase Emulator Suite.)* |
| Dev Mock Token Scoping | **WARNING** | `backend/app/core/security.py` accepts `mock-token-*` and `test-*` when `ENV=dev` or `ENV=test`. Ensure `ENV=prod` in production deployments so mock tokens are rejected. |
| Prompt-Injection Isolation | **PASS** | Untrusted user text and retrieved passages are wrapped in delimiter tags (`<untrusted_input>`, `<claim_to_evaluate>`, `<source_passage>`) and verified by deterministic quote matching. |
| Document Upload Validation | **PASS** | `DocumentProcessor` enforces 10 MB size limits, magic-byte checks (`%PDF-`, `PK\x03\x04` + `word/document.xml`), null-byte rejection for text, and `sanitize_upload_filename` path-traversal defense. |
| SSRF Protection | **PASS** | Citation URL validator blocks loopback, private, and link-local IP ranges before HTTP retrieval. |
| CSV Formula Injection Defense | **PASS** | `ReportGenerator.generate_csv` neutralizes cells beginning with `=`, `+`, `-`, `@`, `\t`. |
| Secrets & `.gitignore` | **PASS** | `.env`, `backend/.env`, `serviceAccountKey.json`, `*.db`, `*.jks`, `*.keystore`, and `key.properties` are excluded in `.gitignore`. No secrets are hardcoded in source files. |
| CORS Configuration | **WARNING** | `backend/.env` sets `CORS_ORIGINS=*` for local development. Restrict `CORS_ORIGINS` to trusted origins in production. |
