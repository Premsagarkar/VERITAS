from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.main import app
from fastapi.testclient import TestClient


def test_404_error_schema(client: TestClient):
    response = client.get("/api/v1/non-existent-route")
    assert response.status_code == 404
    data = response.json()
    assert "error" in data
    assert data["error"]["code"] == "NOT_FOUND"
    assert "message" in data["error"]
    assert "X-Request-ID" in response.headers


def test_422_validation_error_schema(client: TestClient, test_user: AuthenticatedUser):
    app.dependency_overrides[get_current_user] = lambda: test_user

    # Send invalid theme value
    response = client.patch("/api/v1/profile", json={"theme": "neon-rainbow"})
    assert response.status_code == 422
    data = response.json()
    assert "error" in data
    assert data["error"]["code"] == "VALIDATION_ERROR"
    assert "details" in data["error"]
    assert isinstance(data["error"]["details"], list)
