from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.main import app
from fastapi.testclient import TestClient


def test_get_profile_with_auth_override(client: TestClient, test_user: AuthenticatedUser):
    app.dependency_overrides[get_current_user] = lambda: test_user

    response = client.get("/api/v1/profile")
    assert response.status_code == 200
    data = response.json()
    assert data["uid"] == "test-user-123"
    assert data["email"] == "testuser@veritas.ai"
    assert data["email_verified"] is True
    assert data["stats"]["total_verifications"] == 0
    assert data["stats"]["supported_count"] == 0


def test_update_profile_preferences(client: TestClient, test_user: AuthenticatedUser):
    app.dependency_overrides[get_current_user] = lambda: test_user

    payload = {
        "display_name": "Dr. Veritas",
        "theme": "dark",
        "notification_settings": {
            "email": False,
            "push": True,
            "job_completed": True,
        },
    }

    response = client.patch("/api/v1/profile", json=payload)
    assert response.status_code == 200
    data = response.json()
    assert data["display_name"] == "Dr. Veritas"
    assert data["theme"] == "dark"
    assert data["notification_settings"]["email"] is False
    assert data["notification_settings"]["push"] is True


def test_profile_ownership_isolation(client: TestClient):
    # User A
    user_a = AuthenticatedUser(
        uid="user-alpha",
        email="alpha@veritas.ai",
        email_verified=True,
    )
    app.dependency_overrides[get_current_user] = lambda: user_a
    client.patch("/api/v1/profile", json={"display_name": "Alpha Name", "theme": "light"})

    res_a = client.get("/api/v1/profile")
    assert res_a.json()["display_name"] == "Alpha Name"
    assert res_a.json()["theme"] == "light"

    # User B
    user_b = AuthenticatedUser(
        uid="user-beta",
        email="beta@veritas.ai",
        email_verified=True,
    )
    app.dependency_overrides[get_current_user] = lambda: user_b
    res_b = client.get("/api/v1/profile")

    # User B should have separate profile state, not User A's display name
    assert res_b.json()["uid"] == "user-beta"
    assert res_b.json()["display_name"] != "Alpha Name"


def test_register_creates_record_and_is_idempotent(client: TestClient):
    user = AuthenticatedUser(
        uid="new-user-test-99",
        email="newuser99@veritas.ai",
        email_verified=True,
        claims={"name": "New User"},
    )
    app.dependency_overrides[get_current_user] = lambda: user

    # First registration
    res1 = client.post("/api/v1/profile/register", json={"display_name": "New User"})
    assert res1.status_code == 200
    data1 = res1.json()
    assert data1["uid"] == "new-user-test-99"
    assert data1["display_name"] == "New User"

    # Second registration call (idempotent)
    res2 = client.post("/api/v1/profile/register", json={"display_name": "New User"})
    assert res2.status_code == 200
    data2 = res2.json()
    assert data2["uid"] == "new-user-test-99"


def test_unauthenticated_profile_returns_401(client: TestClient):
    app.dependency_overrides.clear()
    res = client.get("/api/v1/profile")
    assert res.status_code == 401

