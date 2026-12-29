from pathlib import Path
from unittest.mock import patch

import yaml
from fastapi.testclient import TestClient

from backend.app.core.config import Settings, settings
from backend.app.main import app


def test_database_url_postgres_normalization():
    s = Settings(DATABASE_URL="postgres://user:pass@db.example.com:5432/veritas")
    assert s.DATABASE_URL == "postgresql://user:pass@db.example.com:5432/veritas"


def test_production_settings_validation_warnings():
    unsafe = Settings(
        ENV="production",
        DATABASE_URL="sqlite:///./veritas.db",
        CORS_ORIGINS=["*"],
        LLM_PROVIDER="gemini",
        GEMINI_API_KEY="",
        FIREBASE_CREDENTIALS_JSON="",
        FIREBASE_CREDENTIALS_PATH="",
    )
    warns = unsafe.validate_production_settings()
    assert len(warns) == 4

    safe = Settings(
        ENV="production",
        DATABASE_URL="postgresql://user:pass@db.example.com:5432/veritas",
        CORS_ORIGINS=["https://veritas-app.web.app"],
        LLM_PROVIDER="gemini",
        GEMINI_API_KEY="fake-key-for-unit-test",
        FIREBASE_CREDENTIALS_JSON='{"type":"service_account"}',
    )
    assert safe.validate_production_settings() == []


def test_health_and_readiness_endpoints():
    client = TestClient(app)
    h = client.get("/health")
    assert h.status_code == 200
    assert h.json()["status"] == "healthy"
    assert "X-Request-ID" in h.headers
    assert h.headers.get("X-Content-Type-Options") == "nosniff"
    assert h.headers.get("X-Frame-Options") == "DENY"

    with patch("backend.app.api.v1.endpoints.health.check_database_health", return_value=(True, None)):
        r_ok = client.get("/ready")
        assert r_ok.status_code == 200
        assert r_ok.json()["status"] == "ready"
        assert r_ok.json()["database"] == "connected"

    with patch("backend.app.api.v1.endpoints.health.check_database_health", return_value=(False, "connection refused")):
        r_fail = client.get("/ready")
        assert r_fail.status_code == 503
        assert r_fail.json()["status"] == "not_ready"


def test_request_size_limit_middleware_rejects_oversized_content_length():
    client = TestClient(app)
    oversized = str(settings.MAX_REQUEST_BODY_BYTES + 1024)
    resp = client.post(
        "/api/v1/citations/verify",
        headers={"Content-Length": oversized, "Authorization": "Bearer mock-token-prodtest"},
        content=b"{}",
    )
    assert resp.status_code == 413
    assert resp.json()["error"]["code"] == "PAYLOAD_TOO_LARGE"


def test_mock_token_rejected_in_production_mode():
    client = TestClient(app)
    with patch.object(settings, "ENV", "production"):
        resp = client.get(
            "/api/v1/verifications",
            headers={"Authorization": "Bearer mock-token-attacker"},
        )
        assert resp.status_code == 401


def test_render_yaml_requirements_and_gitignore():
    root = Path(__file__).resolve().parents[2]
    render_data = yaml.safe_load((root / "render.yaml").read_text(encoding="utf-8"))
    svc = render_data["services"][0]
    assert svc["healthCheckPath"] == "/health"
    assert "$PORT" in svc["startCommand"]
    assert "backend.app.main:app" in svc["startCommand"]

    reqs = (root / "backend" / "requirements.txt").read_text(encoding="utf-8").lower()
    for pkg in ("fastapi", "uvicorn", "psycopg2-binary", "lxml", "pdfplumber", "rapidocr-onnxruntime"):
        assert pkg in reqs

    gi = (root / ".gitignore").read_text(encoding="utf-8")
    for pattern in (".env", "*.db", "*serviceAccountKey*.json"):
        assert pattern in gi
