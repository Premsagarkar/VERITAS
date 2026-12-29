# Security Policy

## Reporting a Vulnerability

If you discover a security vulnerability in **VERITAS** (such as an SSRF bypass, authentication flaw, or secret exposure), please do **not** open a public GitHub issue with exploit details.

Instead, report it privately to the repository maintainer with:
- A clear description of the issue and affected component
- Steps to reproduce or a minimal proof-of-concept
- Potential impact assessment

## Built-in Security Controls

- **SSRF & Network Isolation**: Dynamic DNS resolution, IPv4/IPv6/NAT64 (`64:ff9b::/96`, `64:ff9b:1::/48`) prohibited-range blocking, DNS pinning, TLS SNI preservation, and redirect-by-redirect re-validation.
- **Upload & Parser Guards**: Magic-byte validation, 10–25 MB size limits, 50 MB DOCX ZIP-bomb guard, and 25 MP image decompression-bomb guard.
- **Authentication**: Firebase ID token verification with revocation checks in production (`mock-token-*` disabled when `ENV=production`).
- **HTTP Hardening**: Security response headers (`X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`, `Strict-Transport-Security` in production) and rate limiting.
