from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.main import app
from backend.app.services.audit_service import sanitize_metadata
from fastapi.testclient import TestClient


def test_sanitize_metadata_scrubs_secrets():
    raw = {
        "user_id": "123",
        "action": "LOGIN",
        "password": "supersecretpassword",
        "current_password": "oldpassword123",
        "token": "bearer-token-secret",
        "apiKey": "sk-12345",
        "nested": {
            "auth_token": "secret_token_val",
            "safe_field": "safe_val",
        },
    }
    sanitized = sanitize_metadata(raw)
    assert sanitized["user_id"] == "123"
    assert sanitized["password"] == "[REDACTED]"
    assert sanitized["current_password"] == "[REDACTED]"
    assert sanitized["token"] == "[REDACTED]"
    assert sanitized["apiKey"] == "[REDACTED]"
    assert sanitized["nested"]["auth_token"] == "[REDACTED]"
    assert sanitized["nested"]["safe_field"] == "safe_val"


def test_record_audit_event_via_api(client: TestClient, test_user: AuthenticatedUser):
    app.dependency_overrides[get_current_user] = lambda: test_user

    payload = {
        "action": "AUTH_LOGIN",
        "resource_type": "session",
        "resource_id": "sess-01",
        "metadata": {
            "login_method": "email_password",
            "password": "attempted_password",  # should be redacted
        },
    }

    response = client.post("/api/v1/audit", json=payload)
    assert response.status_code == 200
    data = response.json()
    assert data["action"] == "AUTH_LOGIN"
    assert data["user_id"] == test_user.uid
    assert data["metadata_json"]["login_method"] == "email_password"
    assert data["metadata_json"]["password"] == "[REDACTED]"


def test_list_audit_logs_via_api(client: TestClient, test_user: AuthenticatedUser):
    app.dependency_overrides[get_current_user] = lambda: test_user

    # Add two audit events
    client.post("/api/v1/audit", json={"action": "REPORT_EXPORTED", "resource_type": "report"})
    client.post("/api/v1/audit", json={"action": "VERIFICATION_CREATED", "resource_type": "job"})

    response = client.get("/api/v1/audit")
    assert response.status_code == 200
    logs = response.json()
    assert isinstance(logs, list)
    assert len(logs) >= 2
    actions = [log["action"] for log in logs]
    assert "REPORT_EXPORTED" in actions
    assert "VERIFICATION_CREATED" in actions
