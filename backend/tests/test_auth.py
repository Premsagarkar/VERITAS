from fastapi.testclient import TestClient


def test_missing_token_returns_401(client: TestClient):
    response = client.get("/api/v1/profile")
    assert response.status_code == 401
    data = response.json()
    assert "error" in data
    assert data["error"]["code"] == "UNAUTHORIZED"
    assert "Authorization header" in data["error"]["message"]


def test_invalid_bearer_format_returns_401(client: TestClient):
    response = client.get(
        "/api/v1/profile",
        headers={"Authorization": "Basic dXNlcjpwYXNz"},
    )
    assert response.status_code == 401
    data = response.json()
    assert data["error"]["code"] == "UNAUTHORIZED"


def test_unverified_email_token_is_accepted(client: TestClient):
    # Unverified email accounts are now accepted per CHANGE 3
    response = client.get(
        "/api/v1/profile",
        headers={"Authorization": "Bearer mock-token-unverified-user"},
    )
    assert response.status_code == 200
    data = response.json()
    assert data["uid"] == "unverified-user"
    assert data["email_verified"] is False


def test_valid_mock_token_succeeds(client: TestClient):
    response = client.get(
        "/api/v1/profile",
        headers={"Authorization": "Bearer mock-token-test-user-1"},
    )
    assert response.status_code == 200
    data = response.json()
    assert data["uid"] == "test-user-1"
    assert data["email"] == "test-user-1@veritas.ai"
    assert data["email_verified"] is True
