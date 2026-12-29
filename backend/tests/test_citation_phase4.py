from unittest.mock import AsyncMock, MagicMock, patch

import httpx
import pytest
from fastapi.testclient import TestClient

from backend.app.main import app
from backend.app.schemas.citation import CitationVerdictEnum
from backend.app.services.citation_service import CitationService
from backend.app.verification.comparator import ComparisonResult
from backend.app.verification.models import StanceEnum


def _mock_comparator(stance: StanceEnum, quote: str, quote_valid: bool = True, explanation: str = ""):
    comp = MagicMock()
    comp.compare = AsyncMock(
        return_value=ComparisonResult(
            stance=stance,
            verbatim_quote=quote,
            quote_valid=quote_valid,
            explanation=explanation or "Evaluated against source.",
        )
    )
    return comp


@pytest.mark.asyncio
async def test_doi_supporting_contradicting_mismatch_and_invalid():
    # 1. Valid DOI supporting + strict verbatim quote check
    svc = CitationService(
        comparator=_mock_comparator(
            StanceEnum.SUPPORTS,
            "Jupiter is the largest planet in our solar system.",
        )
    )
    with patch.object(
        svc,
        "resolve_doi_metadata",
        AsyncMock(
            return_value={
                "success": True,
                "textOrError": "NASA observations show Jupiter is the largest planet in our solar system.",
                "title": "Juno Mission",
                "resolvedUrl": "https://doi.org/10.1088/2058-7058/24/09/12",
                "resolvedDoi": "10.1088/2058-7058/24/09/12",
                "authors": ["Jane Doe"],
                "publishedDate": "2024-01",
                "journal": "Physics World",
                "metadataMismatch": False,
                "accessStatus": "OPEN",
            }
        ),
    ):
        res = await svc.verify_citation(
            claim="Jupiter is the largest planet in our solar system.",
            doi="10.1088/2058-7058/24/09/12",
        )
    assert res.verdict == CitationVerdictEnum.CITATION_SUPPORTS
    assert res.quoteValid is True
    assert res.journal == "Physics World"
    assert res.sourceAuthors == ["Jane Doe"]

    # 2. Valid DOI contradicting + metadata mismatch flag
    svc_contra = CitationService(
        comparator=_mock_comparator(
            StanceEnum.CONTRADICTS,
            "Antibiotics do not cure viral infections.",
            explanation="Source refutes claim.",
        )
    )
    with patch.object(
        svc_contra,
        "resolve_doi_metadata",
        AsyncMock(
            return_value={
                "success": True,
                "textOrError": "Clinical guidance confirms antibiotics do not cure viral infections.",
                "title": "PHC Guidance",
                "resolvedUrl": "https://doi.org/10.7748/phc.20.10.5.s6",
                "resolvedDoi": "10.7748/other",
                "authors": [],
                "publishedDate": "2008",
                "journal": "PHC",
                "metadataMismatch": True,
                "accessStatus": "OPEN",
            }
        ),
    ):
        res2 = await svc_contra.verify_citation(
            claim="Antibiotics cure viral infections.",
            doi="10.7748/phc.20.10.5.s6",
        )
    assert res2.verdict == CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT
    assert res2.metadataMismatch is True
    assert "mismatch" in (res2.limitations or "").lower()

    # 3. Malformed DOI
    bad_doi = await svc.resolve_doi_metadata("not-a-valid-doi")
    assert bad_doi["success"] is False
    assert "Malformed DOI" in bad_doi["textOrError"]

    # 4. Fabricated quote from LLM is rejected by strict substring check
    svc_fake_quote = CitationService(
        comparator=_mock_comparator(
            StanceEnum.SUPPORTS,
            "Invented quote not in the actual retrieved text.",
            quote_valid=True,
        )
    )
    res_fake = await svc_fake_quote.verify_citation(
        claim="Water boils at 100 C.",
        citation="Water boils at 100 degrees Celsius at standard atmospheric pressure.",
    )
    assert res_fake.quoteValid is False
    assert res_fake.extractedQuote is None
    assert res_fake.verdict == CitationVerdictEnum.CITATION_PARTIALLY_SUPPORTS


@pytest.mark.asyncio
async def test_url_retrieval_ssrf_paywall_redirect_and_errors():
    svc = CitationService(comparator=_mock_comparator(StanceEnum.NEUTRAL, ""))

    # SSRF & unsafe protocol checks
    for bad_url in (
        "http://127.0.0.1:8000/admin",
        "http://169.254.169.254/latest/meta-data/",
        "http://10.0.0.5/internal",
        "http://localhost/secret",
        "file:///etc/passwd",
        "ftp://example.com/file.txt",
    ):
        res = await svc.verify_citation(claim="Test claim for SSRF check.", url=bad_url)
        assert res.verdict == CitationVerdictEnum.SOURCE_UNAVAILABLE

    # Redirect to private IP blocked
    redirect_resp = MagicMock()
    redirect_resp.is_redirect = True
    redirect_resp.headers = {"Location": "http://127.0.0.1/secret"}
    with patch("backend.app.services.citation_service.is_host_allowed", side_effect=[True, False]):
        with patch("httpx.AsyncClient.get", AsyncMock(return_value=redirect_resp)):
            redir_res = await svc.fetch_url_detailed("https://example.org/redirect")
            assert redir_res["success"] is False
            assert redir_res["isSsrfBlocked"] is True

    # Paywalled HTTP 403
    paywall_resp = MagicMock()
    paywall_resp.is_redirect = False
    paywall_resp.status_code = 403
    with patch("backend.app.services.citation_service.is_host_allowed", return_value=True):
        with patch("httpx.AsyncClient.get", AsyncMock(return_value=paywall_resp)):
            pw_res = await svc.fetch_url_detailed("https://example.org/paywall")
            assert pw_res["success"] is False
            assert pw_res["accessStatus"] == "PAYWALLED"

    # Timeout handling
    with patch("backend.app.services.citation_service.is_host_allowed", return_value=True):
        with patch("httpx.AsyncClient.get", AsyncMock(side_effect=httpx.TimeoutException("timed out"))):
            to_res = await svc.fetch_url_detailed("https://example.org/slow")
            assert to_res["success"] is False
            assert "Timeout" in to_res["textOrError"]


def test_citation_endpoint_auth_and_persistence():
    client = TestClient(app)

    unauth = client.post(
        "/api/v1/citations/verify",
        json={"claim": "Water boils at 100 C.", "doi": "10.1000/test"},
    )
    assert unauth.status_code == 401

    # Validation requires at least one of citation/doi/url
    empty_req = client.post(
        "/api/v1/citations/verify",
        headers={"Authorization": "Bearer mock-token-phase4"},
        json={"claim": "Water boils at 100 C."},
    )
    assert empty_req.status_code == 422

    # Combined DOI + URL mocked at service layer to verify schema & persistence
    with patch("backend.app.services.citation_service.CitationService.verify_citation", AsyncMock()) as mock_vc:
        from backend.app.schemas.citation import CitationVerifyResponse

        mock_vc.return_value = CitationVerifyResponse(
            verdict=CitationVerdictEnum.CITATION_SUPPORTS,
            confidenceScore=0.95,
            claim="Jupiter is the largest planet.",
            citation="10.1088/2058-7058/24/09/12",
            resolvedSourceUrl="https://doi.org/10.1088/2058-7058/24/09/12",
            sourceTitle="Juno Mission",
            extractedQuote="largest planet in our solar system",
            quoteValid=True,
            explanation="Supported.",
            stance="supports",
        )
        ok = client.post(
            "/api/v1/citations/verify",
            headers={"Authorization": "Bearer mock-token-phase4"},
            json={
                "claim": "Jupiter is the largest planet.",
                "doi": "10.1088/2058-7058/24/09/12",
                "url": "https://iopscience.iop.org/article/10.1088/2058-7058/24/09/12",
            },
        )
    assert ok.status_code == 200
    body = ok.json()
    assert body["verdict"] == "CITATION_SUPPORTS"
    assert body["verificationId"] is not None


@pytest.mark.asyncio
async def test_universal_ssrf_dns_rebinding_and_distinct_statuses():
    """Verify DNS pinning, IPv4-mapped IPv6 SSRF, DNS failure, access denied, timeout, and metadata-only."""
    import socket
    from backend.app.services.citation_service import (
        extract_clean_text_from_html,
        resolve_and_validate_host,
    )

    # 1. IPv4-mapped IPv6 & internal hostnames blocked
    for bad in ("127.0.0.1", "::1", "::ffff:127.0.0.1", "service.internal", "printer.local"):
        ok, code, _, _ = resolve_and_validate_host(bad)
        assert ok is False
        assert code == "SSRF_BLOCKED"

    # 2. DNS resolution returning private IP (DNS rebinding guard) -> SSRF_BLOCKED
    with patch(
        "socket.getaddrinfo",
        return_value=[(socket.AF_INET, socket.SOCK_STREAM, 6, "", ("10.0.0.42", 443))],
    ):
        ok, code, _, _ = resolve_and_validate_host("rebind.attacker.example")
        assert ok is False
        assert code == "SSRF_BLOCKED"

    # 3. DNS resolution failure -> DNS_RESOLUTION_FAILED
    with patch("socket.getaddrinfo", side_effect=socket.gaierror("Name or service not known")):
        ok, code, _, _ = resolve_and_validate_host("nonexistent.invalid.domain")
        assert ok is False
        assert code == "DNS_RESOLUTION_FAILED"

    svc = CitationService(comparator=_mock_comparator(StanceEnum.NEUTRAL, ""))

    # 4. Embedded credentials rejected
    cred_res = await svc.fetch_url_detailed("https://user:pass@example.com/secret")
    assert cred_res["success"] is False
    assert cred_res["detailedStatus"] == "SSRF_BLOCKED"
    assert cred_res["isSsrfBlocked"] is True

    # 5. Access denied (403) & Timeout -> distinct detailedStatus
    resp_403 = MagicMock()
    resp_403.is_redirect = False
    resp_403.status_code = 403
    with patch("backend.app.services.citation_service.resolve_and_validate_host", return_value=(True, "OK", "", ["93.184.216.34"])):
        with patch("backend.app.services.citation_service.is_host_allowed", return_value=True):
            with patch("httpx.AsyncClient.get", AsyncMock(return_value=resp_403)):
                r403 = await svc.fetch_url_detailed("https://example.com/private")
                assert r403["detailedStatus"] == "ACCESS_DENIED"
            with patch("httpx.AsyncClient.get", AsyncMock(side_effect=httpx.TimeoutException("timeout"))):
                rto = await svc.fetch_url_detailed("https://example.com/slow")
                assert rto["detailedStatus"] == "TIMEOUT"

    # 6. Metadata-only DOI must return METADATA_ONLY (never CITATION_SUPPORTS)
    with patch.object(
        svc,
        "resolve_doi_metadata",
        AsyncMock(
            return_value={
                "success": True,
                "textOrError": "Title: Paywalled Study. DOI: 10.1000/metaonly.",
                "title": "Paywalled Study",
                "resolvedUrl": "https://doi.org/10.1000/metaonly",
                "resolvedDoi": "10.1000/metaonly",
                "authors": ["A. Author"],
                "publishedDate": "2024",
                "journal": "Journal",
                "metadataMismatch": False,
                "accessStatus": "METADATA_ONLY",
                "detailedStatus": "METADATA_ONLY",
            }
        ),
    ):
        meta_res = await svc.verify_citation(claim="Test claim.", doi="10.1000/metaonly")
        assert meta_res.detailedStatus == "METADATA_ONLY"
        assert meta_res.verdict == CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT
        assert meta_res.confidenceScore == 0.0

    # 7. Structured HTML metadata extraction (JSON-LD + citation_abstract)
    html_sample = (
        '<html><head><meta name="citation_abstract" content="This clinical trial proves efficacy at 95% confidence.">'
        '<script type="application/ld+json">{"articleBody":"Detailed JSON-LD body text for verification."}</script>'
        "</head><body><p>Short header.</p></body></html>"
    )
    extracted = extract_clean_text_from_html(html_sample)
    assert "This clinical trial proves efficacy at 95% confidence." in extracted
    assert "Detailed JSON-LD body text for verification." in extracted


@pytest.mark.asyncio
async def test_nat64_and_ipv6_ssrf_validation():
    """Verify RFC 6052 / RFC 8215 NAT64 public IPv4 is permitted while private/loopback/reserved are blocked."""
    import socket
    from backend.app.services.citation_service import is_ip_blocked, resolve_and_validate_host

    # 1. Public IPv4 embedded in NAT64 (Well-Known 64:ff9b::/96 and Local-Use 64:ff9b:1::/48) -> permitted
    for pub_nat64 in ("64:ff9b::c000:42a1", "64:ff9b::5db8:d822", "64:ff9b:1::5db8:d822"):
        assert is_ip_blocked(pub_nat64) is False
        ok, code, _, ips = resolve_and_validate_host(pub_nat64)
        assert ok is True and code == "OK" and pub_nat64 in ips

    # 2. Private, loopback, link-local, and reserved IPv4 embedded in NAT64 -> blocked
    for bad_nat64 in (
        "64:ff9b::7f00:0001",  # 127.0.0.1 loopback
        "64:ff9b::0a00:0001",  # 10.0.0.1 private
        "64:ff9b::ac10:0001",  # 172.16.0.1 private
        "64:ff9b::c0a8:0101",  # 192.168.1.1 private
        "64:ff9b::a9fe:a9fe",  # 169.254.169.254 link-local metadata
        "64:ff9b::c000:0201",  # 192.0.2.1 TEST-NET-1 reserved
        "64:ff9b:1::0a00:0001",  # RFC 8215 local-use private
    ):
        assert is_ip_blocked(bad_nat64) is True

    # 3. Malicious native IPv6 addresses -> blocked
    for bad_v6 in ("::1", "fe80::1", "fc00::1", "fd12:3456::1", "ff02::1", "2001:db8::1"):
        assert is_ip_blocked(bad_v6) is True

    # 4. Mixed public + prohibited DNS answers -> entire resolution blocked
    with patch(
        "socket.getaddrinfo",
        return_value=[
            (socket.AF_INET, socket.SOCK_STREAM, 6, "", ("93.184.216.34", 443)),
            (socket.AF_INET6, socket.SOCK_STREAM, 6, "", ("64:ff9b::7f00:0001", 443, 0, 0)),
        ],
    ):
        ok, code, _, _ = resolve_and_validate_host("mixed-dns.example.org")
        assert ok is False
        assert code == "SSRF_BLOCKED"

    # 5. DNS returning valid NAT64 public IPv6 -> permitted and pinned
    with patch(
        "socket.getaddrinfo",
        return_value=[
            (socket.AF_INET6, socket.SOCK_STREAM, 6, "", ("64:ff9b::c000:42a1", 443, 0, 0)),
        ],
    ):
        ok, code, _, ips = resolve_and_validate_host("unseen-nat64.example.org")
        assert ok is True and code == "OK"
        assert ips == ["64:ff9b::c000:42a1"]

    # 6. Malicious redirect to NAT64-wrapped loopback -> blocked
    svc = CitationService(comparator=_mock_comparator(StanceEnum.NEUTRAL, ""))
    redir_resp = MagicMock()
    redir_resp.is_redirect = True
    redir_resp.headers = {"Location": "https://[64:ff9b::7f00:0001]/admin"}
    with patch(
        "backend.app.services.citation_service.resolve_and_validate_host",
        side_effect=[
            (True, "OK", "", ["93.184.216.34"]),
            (False, "SSRF_BLOCKED", "SSRF Blocked", []),
        ],
    ):
        with patch("backend.app.services.citation_service.is_host_allowed", return_value=True):
            with patch("httpx.AsyncClient.get", AsyncMock(return_value=redir_resp)):
                r = await svc.fetch_url_detailed("https://unseen-redirect.example.org/start")
                assert r["success"] is False
                assert r["detailedStatus"] == "SSRF_BLOCKED"
                assert r["isSsrfBlocked"] is True


@pytest.mark.asyncio
async def test_bot_challenge_auth_paywall_pdf_and_lxml_extraction():
    """Verify BOT_CHALLENGE, AUTHENTICATION_REQUIRED, PDF_EXTRACTION_FAILED, and lxml noise stripping."""
    from backend.app.services.citation_service import extract_clean_text_from_html

    # 1. lxml main-content extraction strips nav, footer, cookie banner
    html_noisy = (
        "<html><body>"
        "<nav>Home About Contact Sign In</nav>"
        "<div class='cookie-banner'>Accept all cookies to continue</div>"
        "<main><p>Antibiotics are ineffective against viral infections such as influenza and the common cold, "
        "which are caused by viruses rather than bacteria. Proper diagnosis prevents unnecessary prescriptions.</p></main>"
        "<footer>Copyright 2026 All Rights Reserved</footer>"
        "</body></html>"
    )
    cleaned = extract_clean_text_from_html(html_noisy)
    assert "Antibiotics are ineffective against viral infections" in cleaned
    assert "Accept all cookies" not in cleaned
    assert "Copyright 2026" not in cleaned

    svc = CitationService(comparator=_mock_comparator(StanceEnum.NEUTRAL, ""))

    # 2. Cloudflare / CAPTCHA challenge -> BOT_CHALLENGE (never CITATION_DOES_NOT_SUPPORT)
    cf_resp = MagicMock()
    cf_resp.is_redirect = False
    cf_resp.status_code = 200
    cf_resp.headers = {"Content-Type": "text/html"}
    cf_resp.content = b"<html><title>Just a moment...</title><body>Checking your browser before accessing cf-browser-verification</body></html>"

    auth_resp = MagicMock()
    auth_resp.is_redirect = False
    auth_resp.status_code = 401

    bad_pdf_resp = MagicMock()
    bad_pdf_resp.is_redirect = False
    bad_pdf_resp.status_code = 200
    bad_pdf_resp.headers = {"Content-Type": "application/pdf"}
    bad_pdf_resp.content = b"%PDF-1.4\ncorrupt-bytes"

    with patch("backend.app.services.citation_service.resolve_and_validate_host", return_value=(True, "OK", "", ["93.184.216.34"])):
        with patch("backend.app.services.citation_service.is_host_allowed", return_value=True):
            with patch("httpx.AsyncClient.get", AsyncMock(return_value=cf_resp)):
                bot_res = await svc.verify_citation(claim="Test claim.", url="https://protected.example.org/paper")
                assert bot_res.verdict == CitationVerdictEnum.SOURCE_UNAVAILABLE
                assert bot_res.detailedStatus == "BOT_CHALLENGE"
                assert bot_res.accessStatus == "BOT_CHALLENGE"

            with patch("httpx.AsyncClient.get", AsyncMock(return_value=auth_resp)):
                auth_res = await svc.fetch_url_detailed("https://members.example.org/doc")
                assert auth_res["detailedStatus"] == "AUTHENTICATION_REQUIRED"

            with patch("httpx.AsyncClient.get", AsyncMock(return_value=bad_pdf_resp)):
                pdf_res = await svc.fetch_url_detailed("https://repo.example.org/broken.pdf")
                assert pdf_res["detailedStatus"] == "PDF_EXTRACTION_FAILED"


def _make_mock_resp(status_code: int, content: bytes = b"", headers: dict | None = None, is_redirect: bool = False):
    resp = MagicMock()
    resp.status_code = status_code
    resp.content = content
    resp.text = content.decode("utf-8", errors="replace")
    resp.headers = headers or {}
    resp.is_redirect = is_redirect
    return resp


@pytest.mark.asyncio
async def test_http_status_handling_202_204_206_3xx_304_404_429_5xx():
    """Verify universal HTTP status handling across 202, 204, 206, 301-308, 304, 404, 429, 5xx."""
    svc = CitationService(comparator=_mock_comparator(StanceEnum.NEUTRAL, ""))

    with patch("backend.app.services.citation_service.resolve_and_validate_host", return_value=(True, "OK", "", ["93.184.216.34"])):
        with patch("backend.app.services.citation_service.is_host_allowed", return_value=True):
            with patch("backend.app.services.citation_service.asyncio.sleep", AsyncMock()):
                # 1. HTTP 202 async stub -> SOURCE_PENDING (never treated as valid evidence)
                r202_stub = _make_mock_resp(202, b'{"status": "processing", "job_id": "abc"}', {"Content-Type": "application/json"})
                with patch("httpx.AsyncClient.get", AsyncMock(return_value=r202_stub)):
                    res = await svc.fetch_url_detailed("https://api.example.org/report")
                    assert res["success"] is False
                    assert res["detailedStatus"] == "SOURCE_PENDING"
                    assert res["accessStatus"] == "PENDING"

                # 2. HTTP 202 empty body -> SOURCE_PENDING
                r202_empty = _make_mock_resp(202, b"", {"Content-Type": "text/plain"})
                with patch("httpx.AsyncClient.get", AsyncMock(return_value=r202_empty)):
                    res = await svc.fetch_url_detailed("https://api.example.org/empty202")
                    assert res["success"] is False
                    assert res["detailedStatus"] == "SOURCE_PENDING"

                # 3. HTTP 202 with polling Location -> follows & succeeds on 200
                r202_poll = _make_mock_resp(202, b'{"status": "queued"}', {"Location": "/jobs/123/result", "Retry-After": "0.1"})
                r200_final = _make_mock_resp(200, b"<html><title>Report</title><body><main><p>Water boils at 100 degrees Celsius at standard atmospheric pressure.</p></main></body></html>", {"Content-Type": "text/html"})
                with patch("httpx.AsyncClient.get", AsyncMock(side_effect=[r202_poll, r200_final])):
                    res = await svc.fetch_url_detailed("https://api.example.org/jobs/123")
                    assert res["success"] is True
                    assert res["detailedStatus"] == "SOURCE_OPEN"
                    assert "Water boils at 100 degrees Celsius" in res["textOrError"]

                # 4. HTTP 202 with bot challenge -> BOT_CHALLENGE
                r202_bot = _make_mock_resp(202, b"<html><body>Checking your browser before accessing cf-browser-verification</body></html>", {"Content-Type": "text/html"})
                with patch("httpx.AsyncClient.get", AsyncMock(return_value=r202_bot)):
                    res = await svc.fetch_url_detailed("https://waf.example.org/article")
                    assert res["success"] is False
                    assert res["detailedStatus"] == "BOT_CHALLENGE"

                # 5. HTTP 204 No Content -> CONTENT_EXTRACTION_FAILED
                r204 = _make_mock_resp(204, b"")
                with patch("httpx.AsyncClient.get", AsyncMock(return_value=r204)):
                    res = await svc.fetch_url_detailed("https://api.example.org/nocontent")
                    assert res["success"] is False
                    assert res["detailedStatus"] == "CONTENT_EXTRACTION_FAILED"

                # 6. HTTP 206 Partial Content (usable text) -> SOURCE_OPEN
                r206_ok = _make_mock_resp(
                    206,
                    b"Partial content extract: Earth orbits the Sun in approximately 365.25 days.",
                    {"Content-Type": "text/plain", "Content-Range": "bytes 0-72/1024"},
                )
                with patch("httpx.AsyncClient.get", AsyncMock(return_value=r206_ok)):
                    res = await svc.fetch_url_detailed("https://cdn.example.org/notes.txt")
                    assert res["success"] is True
                    assert res["detailedStatus"] == "SOURCE_OPEN"

                # 7. HTTP 206 Partial PDF (truncated) -> PDF_EXTRACTION_FAILED
                r206_pdf = _make_mock_resp(
                    206,
                    b"%PDF-1.7\ntruncated-range-bytes",
                    {"Content-Type": "application/pdf", "Content-Range": "bytes 0-28/50000"},
                )
                with patch("httpx.AsyncClient.get", AsyncMock(return_value=r206_pdf)):
                    res = await svc.fetch_url_detailed("https://cdn.example.org/paper.pdf")
                    assert res["success"] is False
                    assert res["detailedStatus"] == "PDF_EXTRACTION_FAILED"

                # 8. HTTP 307/308 redirects -> safely followed and validated
                r307 = _make_mock_resp(307, b"", {"Location": "https://mirror.example.org/final"}, is_redirect=True)
                r308 = _make_mock_resp(308, b"", {"Location": "/canonical"}, is_redirect=True)
                with patch("httpx.AsyncClient.get", AsyncMock(side_effect=[r307, r308, r200_final])):
                    res = await svc.fetch_url_detailed("https://old.example.org/doc")
                    assert res["success"] is True
                    assert res["finalUrl"] == "https://mirror.example.org/canonical"

                # 9. HTTP 304 Not Modified -> SOURCE_UNAVAILABLE
                r304 = _make_mock_resp(304, b"")
                with patch("httpx.AsyncClient.get", AsyncMock(return_value=r304)):
                    res = await svc.fetch_url_detailed("https://cache.example.org/doc")
                    assert res["success"] is False
                    assert res["detailedStatus"] == "SOURCE_UNAVAILABLE"

                # 10. HTTP 404 Not Found -> RESOURCE_NOT_FOUND
                r404 = _make_mock_resp(404, b"Not Found")
                with patch("httpx.AsyncClient.get", AsyncMock(return_value=r404)):
                    res = await svc.fetch_url_detailed("https://missing.example.org/404")
                    assert res["success"] is False
                    assert res["detailedStatus"] == "RESOURCE_NOT_FOUND"

                # 11. HTTP 429 Retry-After -> recovers on 200, or returns RATE_LIMITED if exhausted
                r429 = _make_mock_resp(429, b"Too Many Requests", {"Retry-After": "0.1"})
                with patch("httpx.AsyncClient.get", AsyncMock(side_effect=[r429, r200_final])):
                    res = await svc.fetch_url_detailed("https://rate.example.org/doc")
                    assert res["success"] is True
                    assert res["detailedStatus"] == "SOURCE_OPEN"

                with patch("httpx.AsyncClient.get", AsyncMock(return_value=r429)):
                    res = await svc.fetch_url_detailed("https://rate.example.org/doc")
                    assert res["success"] is False
                    assert res["detailedStatus"] == "RATE_LIMITED"

                # 12. HTTP 5xx controlled retries -> recovers on 200, or SOURCE_UNAVAILABLE if exhausted
                r503 = _make_mock_resp(503, b"Service Unavailable")
                with patch("httpx.AsyncClient.get", AsyncMock(side_effect=[r503, r503, r200_final])):
                    res = await svc.fetch_url_detailed("https://flaky.example.org/doc")
                    assert res["success"] is True
                    assert res["detailedStatus"] == "SOURCE_OPEN"

                r500 = _make_mock_resp(500, b"Internal Server Error")
                with patch("httpx.AsyncClient.get", AsyncMock(return_value=r500)):
                    res = await svc.fetch_url_detailed("https://broken.example.org/doc")
                    assert res["success"] is False
                    assert res["detailedStatus"] == "SOURCE_UNAVAILABLE"


@pytest.mark.asyncio
async def test_pdf_extraction_fallback_to_pdfplumber():
    """Verify pdfplumber fallback runs when pypdf yields no selectable text."""
    from backend.app.services.citation_service import _extract_pdf_text_with_fallback

    mock_reader = MagicMock()
    mock_reader.is_encrypted = False
    mock_page = MagicMock()
    mock_page.extract_text.return_value = ""
    mock_reader.pages = [mock_page]

    mock_plumber_page = MagicMock()
    mock_plumber_page.extract_text.return_value = "Extracted via pdfplumber fallback: atmospheric pressure."
    mock_plumber_ctx = MagicMock()
    mock_plumber_ctx.__enter__.return_value = MagicMock(pages=[mock_plumber_page])
    mock_plumber_ctx.__exit__.return_value = False

    with patch("pypdf.PdfReader", return_value=mock_reader):
        with patch("pdfplumber.open", return_value=mock_plumber_ctx):
            text, is_enc, err = _extract_pdf_text_with_fallback(b"%PDF-1.4\n...")
            assert is_enc is False
            assert err is None
            assert "Extracted via pdfplumber fallback" in (text or "")


@pytest.mark.asyncio
async def test_temporal_passage_selection_and_date_contradiction_vs_omission():
    """Verify date-bearing passages are preserved in long documents and omission is distinguished from contradiction."""
    from backend.app.services.citation_service import _select_relevant_passages

    # Build a long (>6000 char) synthetic document where the event date is in the opening paragraph
    # and the body repeats non-dated technical details.
    lead = (
        "The Meridian Deep-Sea Observatory was commissioned on October 14, 1998, "
        "to monitor abyssal thermal vents in the Pacific basin."
    )
    filler_sentences = [
        f"Sensor array module {i} transmits salinity and pressure telemetry from the deep ocean floor every six hours."
        for i in range(1, 75)
    ]
    long_doc = lead + " " + " ".join(filler_sentences)
    assert len(long_doc) > 6000

    # Claim asserts wrong year (2004 instead of 1998)
    claim_wrong_year = "The Meridian Deep-Sea Observatory was commissioned in 2004."
    llm_passage, top_passages = _select_relevant_passages(claim_wrong_year, long_doc)
    assert "1998" in llm_passage
    assert "October 14, 1998" in llm_passage

    # Verify explicit date contradiction -> CITATION_CONTRADICTS
    contradict_cmp = _mock_comparator(
        StanceEnum.CONTRADICTS,
        "The Meridian Deep-Sea Observatory was commissioned on October 14, 1998",
        explanation="The source states the observatory was commissioned in 1998, contradicting 2004.",
    )
    svc_contradict = CitationService(comparator=contradict_cmp)
    r_ok = _make_mock_resp(200, f"<html><body><main><p>{long_doc}</p></main></body></html>".encode(), {"Content-Type": "text/html"})

    with patch("backend.app.services.citation_service.resolve_and_validate_host", return_value=(True, "OK", "", ["93.184.216.34"])):
        with patch("backend.app.services.citation_service.is_host_allowed", return_value=True):
            with patch("httpx.AsyncClient.get", AsyncMock(return_value=r_ok)):
                res = await svc_contradict.verify_citation(claim=claim_wrong_year, url="https://ocean.example.org/meridian")
                assert res.verdict == CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT
                assert res.detailedStatus == "CITATION_CONTRADICTS"
                assert res.quoteValid is True
                assert "1998" in (res.extractedQuote or "")

    # Verify date omission (neutral) -> CITATION_DOES_NOT_SUPPORT (NOT CITATION_CONTRADICTS)
    omission_doc = "The Meridian Deep-Sea Observatory monitors abyssal thermal vents in the Pacific basin."
    neutral_cmp = _mock_comparator(
        StanceEnum.NEUTRAL,
        "The Meridian Deep-Sea Observatory monitors abyssal thermal vents",
        explanation="The passage describes the observatory's purpose but omits its commissioning date.",
    )
    svc_neutral = CitationService(comparator=neutral_cmp)
    r_omit = _make_mock_resp(200, f"<html><body><main><p>{omission_doc}</p></main></body></html>".encode(), {"Content-Type": "text/html"})

    with patch("backend.app.services.citation_service.resolve_and_validate_host", return_value=(True, "OK", "", ["93.184.216.34"])):
        with patch("backend.app.services.citation_service.is_host_allowed", return_value=True):
            with patch("httpx.AsyncClient.get", AsyncMock(return_value=r_omit)):
                res = await svc_neutral.verify_citation(claim=claim_wrong_year, url="https://ocean.example.org/meridian-nodate")
                assert res.verdict == CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT
                assert res.detailedStatus == "CITATION_DOES_NOT_SUPPORT"

    # Verify publication date & date range preservation in _select_relevant_passages
    range_doc = (
        "Annual climate archive. " + " ".join(filler_sentences) +
        " The Northern Expedition operated continuously between 1982 and 1987 across three polar stations."
    )
    lp_range, _ = _select_relevant_passages("The Northern Expedition operated from 1990 to 1995.", range_doc)
    assert "1982" in lp_range and "1987" in lp_range


@pytest.mark.asyncio
@pytest.mark.parametrize(
    "category,claim,source_text,stance,quote,expected_verdict,expected_detailed",
    [
        (
            "chemical_formula_support",
            "Sulfuric acid has the chemical formula H2SO4.",
            "Industrial chemistry notes: Sulfuric acid (H2SO4) is a strong mineral acid.",
            StanceEnum.SUPPORTS,
            "Sulfuric acid (H2SO4) is a strong mineral acid.",
            CitationVerdictEnum.CITATION_SUPPORTS,
            "CITATION_SUPPORTS",
        ),
        (
            "chemical_formula_contradict",
            "Methane has the chemical formula CO2.",
            "Atmospheric chemistry: Methane has the molecular formula CH4, whereas carbon dioxide is CO2.",
            StanceEnum.CONTRADICTS,
            "Methane has the molecular formula CH4, whereas carbon dioxide is CO2.",
            CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT,
            "CITATION_CONTRADICTS",
        ),
        (
            "numerical_contradiction",
            "The speed of light in vacuum is approximately 150,000 kilometers per second.",
            "Physics constants: In vacuum, light travels at 299,792 kilometers per second.",
            StanceEnum.CONTRADICTS,
            "In vacuum, light travels at 299,792 kilometers per second.",
            CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT,
            "CITATION_CONTRADICTS",
        ),
        (
            "measurement_unit_conversion",
            "Pure water boils at 212 degrees Fahrenheit (100 degrees Celsius) at standard pressure.",
            "Thermodynamics lab: At 1 atm, pure water boils at 100 degrees Celsius, which equals 212 degrees Fahrenheit.",
            StanceEnum.SUPPORTS,
            "At 1 atm, pure water boils at 100 degrees Celsius, which equals 212 degrees Fahrenheit.",
            CitationVerdictEnum.CITATION_SUPPORTS,
            "CITATION_SUPPORTS",
        ),
        (
            "entity_identity_contradiction",
            "Penicillin was discovered by Louis Pasteur in 1928.",
            "Medical history: Alexander Fleming discovered penicillin in 1928 at St Mary's Hospital.",
            StanceEnum.CONTRADICTS,
            "Alexander Fleming discovered penicillin in 1928 at St Mary's Hospital.",
            CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT,
            "CITATION_CONTRADICTS",
        ),
        (
            "negation_qualifier",
            "Antibiotics are always effective against viral influenza.",
            "Clinical guidelines: Antibiotics target bacteria and are never effective against viral infections such as influenza.",
            StanceEnum.CONTRADICTS,
            "Antibiotics target bacteria and are never effective against viral infections such as influenza.",
            CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT,
            "CITATION_CONTRADICTS",
        ),
        (
            "unrelated_evidence",
            "Saturn's rings are composed primarily of water ice.",
            "Botany field guide: Oak trees produce acorns during the autumn season.",
            StanceEnum.NEUTRAL,
            "Oak trees produce acorns during the autumn season.",
            CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT,
            "CITATION_DOES_NOT_SUPPORT",
        ),
        (
            "insufficient_unverified_quote",
            "Graphene exhibits high electrical conductivity at room temperature.",
            "Materials science overview: Graphene is a two-dimensional carbon allotrope.",
            StanceEnum.SUPPORTS,
            "Fabricated quote not present in source text at all.",
            CitationVerdictEnum.CITATION_PARTIALLY_SUPPORTS,
            "INSUFFICIENT_EVIDENCE",
        ),
    ],
)
async def test_claim_verification_matrix(
    category, claim, source_text, stance, quote, expected_verdict, expected_detailed
):
    """Matrix covering chemical formulas, numbers, units, entities, negation, unrelated & insufficient evidence."""
    svc = CitationService(comparator=_mock_comparator(stance, quote))
    res = await svc.verify_citation(claim=claim, citation=source_text)
    assert res.verdict == expected_verdict, f"Failed {category}: got {res.verdict}"
    assert res.detailedStatus == expected_detailed, f"Failed {category}: got {res.detailedStatus}"


@pytest.mark.asyncio
async def test_http_400_502_504_and_ssl_certificate_error():
    """Verify HTTP 400, 502/504 exhaustions, and TLS/SSL certificate error handling."""
    svc = CitationService(comparator=_mock_comparator(StanceEnum.NEUTRAL, ""))

    with patch("backend.app.services.citation_service.resolve_and_validate_host", return_value=(True, "OK", "", ["93.184.216.34"])):
        with patch("backend.app.services.citation_service.is_host_allowed", return_value=True):
            with patch("backend.app.services.citation_service.asyncio.sleep", AsyncMock()):
                # HTTP 400 Bad Request
                r400 = _make_mock_resp(400, b"Bad Request")
                with patch("httpx.AsyncClient.get", AsyncMock(return_value=r400)):
                    res = await svc.fetch_url_detailed("https://api.example.org/bad?q=1")
                    assert res["success"] is False
                    assert res["detailedStatus"] == "SOURCE_UNAVAILABLE"
                    assert "HTTP 400" in res["textOrError"]

                # HTTP 502 / 504 exhausted
                for code in (502, 504):
                    r5xx = _make_mock_resp(code, b"Gateway Error")
                    with patch("httpx.AsyncClient.get", AsyncMock(return_value=r5xx)):
                        res = await svc.fetch_url_detailed(f"https://gw.example.org/{code}")
                        assert res["success"] is False
                        assert res["detailedStatus"] == "SOURCE_UNAVAILABLE"
                        assert f"HTTP {code}" in res["textOrError"]

                # Invalid TLS/SSL certificate error
                with patch("httpx.AsyncClient.get", AsyncMock(side_effect=httpx.ConnectError("[SSL: CERTIFICATE_VERIFY_FAILED] certificate verify failed"))):
                    res = await svc.fetch_url_detailed("https://expired-cert.example.org/")
                    assert res["success"] is False
                    assert res["detailedStatus"] == "SOURCE_UNAVAILABLE"
                    assert "certificate verification failed" in res["textOrError"].lower()


@pytest.mark.asyncio
async def test_citation_endpoint_firestore_verdict_mapping():
    """Verify /api/v1/citations/verify maps neutral CITATION_DOES_NOT_SUPPORT to UNSUPPORTED (not CONTRADICTED)."""
    from fastapi.testclient import TestClient
    from backend.app.main import app
    from backend.app.schemas.citation import CitationVerifyResponse

    mock_fs = MagicMock()
    neutral_resp = CitationVerifyResponse(
        verdict=CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT,
        confidenceScore=0.85,
        claim="Test neutral claim.",
        citation="https://example.org/unrelated",
        detailedStatus="CITATION_DOES_NOT_SUPPORT",
        explanation="Source does not support the claim.",
        stance="neutral",
    )

    with patch("backend.app.services.citation_service.CitationService.verify_citation", AsyncMock(return_value=neutral_resp)):
        with patch("backend.app.api.v1.endpoints.citations.FirestoreService.get_instance", return_value=mock_fs):
            client = TestClient(app)
            resp = client.post(
                "/api/v1/citations/verify",
                json={"claim": "Test neutral claim.", "url": "https://example.org/unrelated"},
                headers={"Authorization": "Bearer mock-token-audit"},
            )
            assert resp.status_code == 200
            created = mock_fs.create_verification.call_args[0][0]
            assert created["verdict"] == "UNSUPPORTED"
            assert created["contradictedCount"] == 0
            assert created["unsupportedCount"] == 1
