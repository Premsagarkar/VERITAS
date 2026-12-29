import pytest
from backend.app.schemas.citation import CitationVerdictEnum, CitationVerifyResponse
from backend.app.services.citation_service import (
    CitationService,
    extract_clean_text_from_html,
    is_host_allowed,
    is_ip_blocked,
)
from backend.app.verification.comparator import LLMPassageComparator
from backend.app.verification.llm.fake_llm import FakeLLM
from fastapi.testclient import TestClient


# ---------------------------------------------------------------------------
# SSRF Protection Tests
# ---------------------------------------------------------------------------

def test_ssrf_ip_blocking():
    """Verify that private, loopback, link-local, and cloud metadata IPs are blocked."""
    assert is_ip_blocked("127.0.0.1") is True
    assert is_ip_blocked("127.0.1.1") is True
    assert is_ip_blocked("10.0.0.1") is True
    assert is_ip_blocked("192.168.1.1") is True
    assert is_ip_blocked("172.16.0.1") is True
    assert is_ip_blocked("172.31.255.255") is True
    assert is_ip_blocked("169.254.169.254") is True  # AWS/GCP Metadata
    assert is_ip_blocked("0.0.0.0") is True
    assert is_ip_blocked("::1") is True
    assert is_ip_blocked("fc00::1") is True
    assert is_ip_blocked("fe80::1") is True

    # Public IPs should NOT be blocked
    assert is_ip_blocked("8.8.8.8") is False
    assert is_ip_blocked("1.1.1.1") is False
    assert is_ip_blocked("140.82.121.4") is False


def test_ssrf_hostname_blocking():
    """Verify that localhost and metadata hostnames are disallowed."""
    assert is_host_allowed("localhost") is False
    assert is_host_allowed("127.0.0.1") is False
    assert is_host_allowed("metadata.google.internal") is False
    assert is_host_allowed("169.254.169.254") is False


def test_html_text_cleaning():
    """Verify HTML tags and scripts are safely stripped."""
    html = "<html><head><script>alert(1)</script><style>body {color: red}</style></head><body><h1>Hello World</h1><p>Test &amp; paragraph.</p></body></html>"
    text = extract_clean_text_from_html(html)
    assert "alert(1)" not in text
    assert "color: red" not in text
    assert "Hello World" in text
    assert "Test & paragraph." in text


import json

# ---------------------------------------------------------------------------
# Citation Decision Rules Tests
# ---------------------------------------------------------------------------

@pytest.mark.asyncio
async def test_citation_decision_supports():
    """Test deterministic citation decision when source directly supports the claim."""
    mock_llm = FakeLLM(
        default_response=json.dumps({
            "stance": "supports",
            "quote": "The James Webb Space Telescope was successfully launched on December 25, 2021.",
            "explanation": "Directly corroborates launch date.",
        })
    )
    service = CitationService(comparator=LLMPassageComparator(mock_llm))

    res = await service.verify_citation(
        claim="The James Webb Space Telescope was launched in December 2021.",
        citation="The James Webb Space Telescope was successfully launched on December 25, 2021 from Kourou.",
    )

    assert res.verdict == CitationVerdictEnum.CITATION_SUPPORTS
    assert res.confidenceScore >= 0.90
    assert res.quoteValid is True
    assert "December 25, 2021" in res.extractedQuote


@pytest.mark.asyncio
async def test_citation_decision_partially_supports():
    """Test partial support when quote is brief or missing."""
    mock_llm = FakeLLM(
        default_response=json.dumps({
            "stance": "supports",
            "quote": "JWST",
            "explanation": "Mentions telescope.",
        })
    )
    service = CitationService(comparator=LLMPassageComparator(mock_llm))

    res = await service.verify_citation(
        claim="JWST operates at the Sun-Earth L2 Lagrange point.",
        citation="JWST operations and orbital mechanics overview.",
    )

    assert res.verdict == CitationVerdictEnum.CITATION_PARTIALLY_SUPPORTS
    assert res.confidenceScore == 0.75


@pytest.mark.asyncio
async def test_citation_decision_does_not_support_contradiction():
    """Test citation does not support when evidence contradicts."""
    mock_llm = FakeLLM(
        default_response=json.dumps({
            "stance": "contradicts",
            "quote": "Water boils at 100 degrees Celsius under standard atmospheric pressure.",
            "explanation": "Disagrees with 50 degrees claim.",
        })
    )
    service = CitationService(comparator=LLMPassageComparator(mock_llm))

    res = await service.verify_citation(
        claim="Water boils at 50 degrees Celsius at 1 atmosphere.",
        citation="Water boils at 100 degrees Celsius under standard atmospheric pressure.",
    )

    assert res.verdict == CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT
    assert res.confidenceScore >= 0.85


@pytest.mark.asyncio
async def test_citation_ssrf_blocked_url():
    """Test that attempting to verify against internal network returns SOURCE_UNAVAILABLE."""
    service = CitationService()
    res = await service.verify_citation(
        claim="Internal secret database holds user credentials.",
        citation="http://127.0.0.1:8000/internal-secrets",
    )

    assert res.verdict == CitationVerdictEnum.SOURCE_UNAVAILABLE
    assert res.isSsrfBlocked is True
    assert "SSRF Blocked" in res.explanation


# ---------------------------------------------------------------------------
# API Endpoints Integration Tests
# ---------------------------------------------------------------------------

def test_citations_verify_api(auth_client: TestClient):
    """Test POST /api/v1/citations/verify endpoint."""
    payload = {
        "claim": "Python was created by Guido van Rossum and first released in 1991.",
        "citation": "Python was conceived in the late 1980s by Guido van Rossum and released in 1991.",
    }
    response = auth_client.post("/api/v1/citations/verify", json=payload)
    assert response.status_code == 200
    data = response.json()
    assert "verdict" in data
    assert "confidenceScore" in data
    assert data["claim"] == payload["claim"]


def test_notifications_token_and_test_api(auth_client: TestClient):
    """Test FCM token registration and test notification endpoints."""
    token_payload = {
        "token": "fcm_mock_device_token_abc123456789",
        "deviceType": "android",
        "appVersion": "1.0.0",
    }
    response = auth_client.post("/api/v1/notifications/token", json=token_payload)
    assert response.status_code == 200
    assert response.json()["success"] is True

    # Test notification dispatch
    test_res = auth_client.post("/api/v1/notifications/test")
    assert test_res.status_code == 200
    assert test_res.json()["success"] is True


def test_user_data_export_and_purge(auth_client: TestClient):
    """Test GDPR user data export and account purge endpoints."""
    # 1. Export data
    export_res = auth_client.get("/api/v1/users/me/export")
    assert export_res.status_code == 200
    export_data = export_res.json()
    assert "userId" in export_data
    assert "verifications" in export_data
    assert "auditLogs" in export_data

    # 2. Delete account & purge
    delete_res = auth_client.delete("/api/v1/users/me")
    assert delete_res.status_code == 200
    assert delete_res.json()["success"] is True
