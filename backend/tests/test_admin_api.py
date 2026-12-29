import pytest
from datetime import datetime
from fastapi.testclient import TestClient
from sqlalchemy.orm import Session

from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.main import app
from backend.app.models.audit_log import AuditLog
from backend.app.models.job import Job
from backend.app.models.usage_event import UsageEvent


@pytest.fixture
def non_admin_client(client: TestClient, test_user: AuthenticatedUser) -> TestClient:
    app.dependency_overrides[get_current_user] = lambda: test_user
    return client


@pytest.fixture
def admin_client(client: TestClient, admin_user: AuthenticatedUser) -> TestClient:
    app.dependency_overrides[get_current_user] = lambda: admin_user
    return client


def test_admin_metrics_unauthenticated_returns_401(client: TestClient):
    app.dependency_overrides.pop(get_current_user, None)
    response = client.get("/api/v1/admin/metrics")
    assert response.status_code == 401


def test_admin_metrics_non_admin_returns_403(non_admin_client: TestClient):
    response = non_admin_client.get("/api/v1/admin/metrics")
    assert response.status_code == 403
    data = response.json()
    assert "Administrator privileges required" in data["error"]["message"]


def test_admin_failed_jobs_non_admin_returns_403(non_admin_client: TestClient):
    response = non_admin_client.get("/api/v1/admin/failed-jobs")
    assert response.status_code == 403


def test_admin_metrics_correctness_on_seeded_data(admin_client: TestClient, db_session: Session):
    # Seed distinct jobs with various statuses
    job1 = Job(
        id="job-admin-001",
        user_id="user-alpha",
        verification_id="ver-001",
        text="Sample verification text alpha",
        status="COMPLETED",
        progress=1.0,
        claims_count=5,
        created_at=datetime.utcnow(),
    )
    job2 = Job(
        id="job-admin-002",
        user_id="user-beta",
        verification_id="ver-002",
        text="Sample verification text beta",
        status="FAILED",
        progress=0.4,
        claims_count=2,
        error_message="Connection timeout while contacting Wikipedia API",
        created_at=datetime.utcnow(),
    )
    job3 = Job(
        id="job-admin-003",
        user_id="user-gamma",
        verification_id="ver-003",
        text="Sample verification text gamma",
        status="PROCESSING",
        progress=0.2,
        claims_count=3,
        created_at=datetime.utcnow(),
    )
    db_session.add_all([job1, job2, job3])

    # Seed usage events for providers
    event1 = UsageEvent(
        id="use-001",
        user_id="user-alpha",
        event_type="LLM_ANTHROPIC",
        tokens_used=1500,
        cost_usd=0.045,
        latency_ms=1200,
        model_name="claude-3-5-sonnet",
    )
    event2 = UsageEvent(
        id="use-002",
        user_id="user-alpha",
        event_type="RETRIEVAL_WIKIPEDIA",
        tokens_used=0,
        cost_usd=0.0,
        latency_ms=350,
    )
    db_session.add_all([event1, event2])

    # Seed audit error log
    audit_err = AuditLog(
        id="audit-err-001",
        user_id="user-beta",
        action="VERIFICATION_FAILED_ERROR",
        resource_type="verification",
        resource_id="ver-002",
        created_at=datetime.utcnow(),
    )
    db_session.add(audit_err)
    db_session.commit()

    response = admin_client.get("/api/v1/admin/metrics")
    assert response.status_code == 200
    data = response.json()

    # Verify counts
    assert data["usersCount"] >= 3  # user-alpha, user-beta, user-gamma
    assert data["totalJobs"] >= 3
    assert data["claimsProcessed"] >= 10
    assert data["jobsByStatus"]["COMPLETED"] >= 1
    assert data["jobsByStatus"]["FAILED"] >= 1
    assert data["jobsByStatus"]["PROCESSING"] >= 1
    assert data["systemErrors"] >= 2  # 1 failed job + 1 audit error

    # Verify provider usage breakdown
    assert "anthropic" in data["apiUsagePerProvider"]
    assert data["apiUsagePerProvider"]["anthropic"]["calls"] >= 1
    assert data["apiUsagePerProvider"]["anthropic"]["tokens"] >= 1500

    # Verify failed jobs privacy protection (No private text or claim fields)
    assert len(data["failedJobs"]) >= 1
    failed_job = next(j for j in data["failedJobs"] if j["jobId"] == "job-admin-002")
    assert failed_job["errorCategory"] == "TIMEOUT_ERROR"
    assert "text" not in failed_job
    assert "claims" not in failed_job
    assert "original_text" not in failed_job

    # Verify dedicated /api/v1/admin/failed-jobs endpoint
    failed_resp = admin_client.get("/api/v1/admin/failed-jobs")
    assert failed_resp.status_code == 200
    failed_list = failed_resp.json()
    assert isinstance(failed_list, list)
    assert any(fj["jobId"] == "job-admin-002" for fj in failed_list)
