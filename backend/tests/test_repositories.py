from backend.app.repositories import (
    AuditLogRepository,
    JobRepository,
    UsageEventRepository,
)
from sqlalchemy.orm import Session


def test_job_repository_operations(db_session: Session):
    repo = JobRepository(db_session)

    # 1. Create job
    job = repo.create_job(
        user_id="user-123",
        text="The earth revolves around the sun.",
        status="PENDING",
    )
    assert job.id is not None
    assert job.user_id == "user-123"
    assert job.status == "PENDING"

    # 2. Get by ID and user
    fetched = repo.get_by_user_and_id(user_id="user-123", job_id=job.id)
    assert fetched is not None
    assert fetched.text == "The earth revolves around the sun."

    # 3. Update status
    updated = repo.update_job_status(
        job=job,
        status="COMPLETED",
        verdict="SUPPORTED",
        confidence_score=0.98,
        claims_count=1,
    )
    assert updated.status == "COMPLETED"
    assert updated.verdict == "SUPPORTED"
    assert updated.confidence_score == 0.98

    # 4. List by user
    jobs = repo.list_by_user("user-123")
    assert len(jobs) == 1

    # 5. Delete job
    repo.delete(job)
    assert repo.get_by_id(job.id) is None


def test_audit_repository_operations(db_session: Session):
    repo = AuditLogRepository(db_session)

    log = repo.log_action(
        user_id="user-789",
        action="AUTH_LOGIN",
        resource_type="auth",
        ip_address="127.0.0.1",
        metadata_json={"method": "email"},
    )
    assert log.id is not None
    assert log.action == "AUTH_LOGIN"

    logs = repo.list_by_user("user-789")
    assert len(logs) == 1
    assert logs[0].metadata_json["method"] == "email"


def test_usage_repository_operations(db_session: Session):
    repo = UsageEventRepository(db_session)

    repo.log_event(
        user_id="user-999",
        event_type="LLM_CLAIM_EXTRACTION",
        tokens_used=150,
        cost_usd=0.003,
        latency_ms=450,
        model_name="gpt-4o",
    )
    repo.log_event(
        user_id="user-999",
        event_type="LLM_STANCE_CLASSIFICATION",
        tokens_used=250,
        cost_usd=0.005,
        latency_ms=620,
        model_name="gpt-4o",
    )

    summary = repo.get_user_summary("user-999")
    assert summary["total_events"] == 2
    assert summary["total_tokens"] == 400
    assert round(summary["total_cost_usd"], 4) == 0.008
