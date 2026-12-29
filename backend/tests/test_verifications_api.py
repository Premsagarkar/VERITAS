import json

import pytest
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.main import app
from backend.app.models.job import Job
from backend.app.services.firestore_service import FirestoreService
from backend.app.services.verification_worker import run_verification_job_async
from backend.app.verification.llm.fake_llm import FakeLLM
from backend.app.verification.retrieval.base import EvidenceProvider
from backend.app.verification.retrieval.models import Passage
from backend.app.verification.retrieval.orchestrator import RetrievalOrchestrator


class MockProvider(EvidenceProvider):
    @property
    def name(self) -> str:
        return "mock_sci"

    async def search(self, query: str, limit: int = 5) -> list[Passage]:
        return [
            Passage(
                source_name="NASA Official",
                title="Thermophysical Properties of Water",
                url="https://nasa.gov/chemistry/water",
                published_date=None,
                text_passage="Water boils at 100 degrees Celsius at sea level under standard atmospheric pressure.",
                provider="mock_sci",
            )
        ]


@pytest.fixture(autouse=True)
def clean_stores():
    FirestoreService.reset_in_memory_store()
    yield
    FirestoreService.reset_in_memory_store()


@pytest.fixture
def user_a():
    return AuthenticatedUser(
        uid="user-a-123",
        email="usera@veritas.ai",
        email_verified=True,
    )


@pytest.fixture
def user_b():
    return AuthenticatedUser(
        uid="user-b-456",
        email="userb@veritas.ai",
        email_verified=True,
    )


def test_create_verification_success(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a

    resp = client.post(
        "/api/v1/verifications",
        json={"text": "Water boils at 100 degrees Celsius at standard atmospheric pressure."},
    )
    assert resp.status_code == 202
    data = resp.json()
    assert "verificationId" in data
    assert "jobId" in data

    # Check Firestore
    fs = FirestoreService.get_instance()
    verif = fs.get_verification(data["verificationId"], owner_id="user-a-123")
    assert verif is not None
    assert verif["ownerId"] == "user-a-123"
    assert verif["status"] in ("QUEUED", "COMPLETED", "PROCESSING")


def test_input_validation_length_limits(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a

    # Too short (< 10 chars)
    resp = client.post(
        "/api/v1/verifications",
        json={"text": "Short"},
    )
    assert resp.status_code == 422


def test_ownership_isolation_user_a_cannot_be_accessed_by_user_b(client, user_a, user_b):
    # 1. User A creates verification
    app.dependency_overrides[get_current_user] = lambda: user_a
    create_resp = client.post(
        "/api/v1/verifications",
        json={"text": "This is a secret document submitted by User A for analysis."},
    )
    assert create_resp.status_code == 202
    v_id = create_resp.json()["verificationId"]
    job_id = create_resp.json()["jobId"]

    # User A can access
    detail_a = client.get(f"/api/v1/verifications/{v_id}")
    assert detail_a.status_code == 200

    # 2. Switch to User B
    app.dependency_overrides[get_current_user] = lambda: user_b

    # User B cannot access verification detail (returns 404, never leaks existence)
    detail_b = client.get(f"/api/v1/verifications/{v_id}")
    assert detail_b.status_code == 404

    # User B cannot list User A's claims
    claims_b = client.get(f"/api/v1/verifications/{v_id}/claims")
    assert claims_b.status_code == 404

    # User B cannot list User A's sources
    sources_b = client.get(f"/api/v1/verifications/{v_id}/sources")
    assert sources_b.status_code == 404

    # User B cannot bookmark User A's verification
    save_b = client.post(f"/api/v1/verifications/{v_id}/save")
    assert save_b.status_code == 404

    # User B cannot delete User A's verification
    del_b = client.delete(f"/api/v1/verifications/{v_id}")
    assert del_b.status_code == 404

    # User B cannot view User A's job status
    job_b = client.get(f"/api/v1/jobs/{job_id}")
    assert job_b.status_code == 404


def test_pagination_and_search_filters(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a
    fs = FirestoreService.get_instance()

    # Create test fixtures
    for i in range(5):
        fs.create_verification(
            {
                "id": f"v-test-{i}",
                "ownerId": "user-a-123",
                "text": f"Fact checking statement number {i} regarding climate science",
                "title": f"Climate Statement {i}",
                "status": "COMPLETED",
                "verdict": "SUPPORTED" if i % 2 == 0 else "CONTRADICTED",
                "confidenceScore": 0.85,
            }
        )

    # 1. Search filter
    resp = client.get("/api/v1/verifications?q=Statement 2")
    assert resp.status_code == 200
    data = resp.json()
    assert data["total"] == 1
    assert data["items"][0]["id"] == "v-test-2"

    # 2. Verdict filter
    resp_v = client.get("/api/v1/verifications?verdict=CONTRADICTED")
    assert resp_v.status_code == 200
    assert resp_v.json()["total"] == 2

    # 3. Cursor pagination
    resp_page1 = client.get("/api/v1/verifications?limit=2")
    assert resp_page1.status_code == 200
    d1 = resp_page1.json()
    assert len(d1["items"]) == 2
    assert d1["hasMore"] is True
    assert d1["nextCursor"] is not None

    cursor = d1["nextCursor"]
    resp_page2 = client.get(f"/api/v1/verifications?limit=2&cursor={cursor}")
    assert resp_page2.status_code == 200
    d2 = resp_page2.json()
    assert len(d2["items"]) == 2
    # Ensure no overlap
    ids_1 = {x["id"] for x in d1["items"]}
    ids_2 = {x["id"] for x in d2["items"]}
    assert ids_1.isdisjoint(ids_2)


def test_save_unsave_and_saved_endpoint(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a
    fs = FirestoreService.get_instance()
    fs.create_verification(
        {
            "id": "v-save-test",
            "ownerId": "user-a-123",
            "text": "An important verification to save for offline reference.",
            "title": "Important Finding",
            "status": "COMPLETED",
            "saved": False,
        }
    )

    # Initial saved list is empty
    resp_saved_0 = client.get("/api/v1/saved")
    assert resp_saved_0.status_code == 200
    assert resp_saved_0.json()["total"] == 0

    # Save
    resp_save = client.post("/api/v1/verifications/v-save-test/save")
    assert resp_save.status_code == 200
    assert resp_save.json()["saved"] is True

    # Saved list now contains 1
    resp_saved_1 = client.get("/api/v1/saved")
    assert resp_saved_1.status_code == 200
    assert resp_saved_1.json()["total"] == 1
    assert resp_saved_1.json()["items"][0]["id"] == "v-save-test"

    # Unsave
    resp_unsave = client.delete("/api/v1/verifications/v-save-test/save")
    assert resp_unsave.status_code == 200
    assert resp_unsave.json()["saved"] is False

    # Saved list is empty again
    resp_saved_2 = client.get("/api/v1/saved")
    assert resp_saved_2.status_code == 200
    assert resp_saved_2.json()["total"] == 0


def test_delete_cascades_subcollections_and_job(client, user_a, db_session):
    app.dependency_overrides[get_current_user] = lambda: user_a
    fs = FirestoreService.get_instance()
    v_id = "v-cascade-test"
    job_id = "j-cascade-test"

    fs.create_verification({"id": v_id, "ownerId": "user-a-123", "text": "Testing cascade deletion"})
    fs.add_claim(v_id, {"id": "CLM-001", "originalClaim": "Test claim", "resolvedClaim": "Test claim", "verdict": "SUPPORTED", "confidenceScore": 0.9})
    fs.add_source(v_id, {"id": "SRC-001", "sourceName": "Test Source", "title": "Source", "url": "https://example.com/src", "provider": "mock"})

    # Also add DB job
    db_job = Job(id=job_id, user_id="user-a-123", verification_id=v_id, text="Testing cascade", status="COMPLETED")
    db_session.add(db_job)
    db_session.commit()

    # Delete
    del_resp = client.delete(f"/api/v1/verifications/{v_id}")
    assert del_resp.status_code == 200

    # Verification is gone
    assert client.get(f"/api/v1/verifications/{v_id}").status_code == 404
    # Claims subcollection is gone
    assert fs.list_claims(v_id, owner_id="user-a-123") == []
    # Sources subcollection is gone
    assert fs.list_sources(v_id, owner_id="user-a-123")[0] == []


@pytest.mark.asyncio
async def test_worker_status_transitions_and_completion():
    fs = FirestoreService.get_instance()
    v_id = "v-worker-test"
    j_id = "j-worker-test"
    user_id = "user-a-123"

    fs.create_verification({"id": v_id, "ownerId": user_id, "text": "Water boils at 100 degrees Celsius at sea level."})
    fs.create_job({"jobId": j_id, "verificationId": v_id, "ownerId": user_id, "status": "QUEUED"})

    fake_llm = FakeLLM(
        response_queue=[
            # 1. Claim extraction
            json.dumps({
                "claims": [
                    {
                        "claim": "Water boils at 100 degrees Celsius at sea level.",
                        "original_span": "Water boils at 100 degrees Celsius at sea level.",
                        "category": "scientific",
                        "checkable": True,
                    }
                ]
            }),
            # 2. Comparator
            json.dumps({
                "stance": "supports",
                "quote": "Water boils at 100 degrees Celsius at sea level under standard atmospheric pressure.",
                "explanation": "Corroborates exact boiling point.",
            }),
        ]
    )
    mock_retrieval = RetrievalOrchestrator(providers=[MockProvider()])

    await run_verification_job_async(
        job_id=j_id,
        verification_id=v_id,
        user_id=user_id,
        text="Water boils at 100 degrees Celsius at sea level.",
        llm=fake_llm,
        retrieval=mock_retrieval,
    )

    # Check job completed
    job = fs.get_job(j_id, owner_id=user_id)
    assert job["status"] == "COMPLETED"
    assert job["progress"] == 100.0
    assert job["verdict"] == "SUPPORTED"

    # Check verification completed
    verif = fs.get_verification(v_id, owner_id=user_id)
    assert verif["status"] == "COMPLETED"
    assert verif["verdict"] == "SUPPORTED"
    assert verif["claimCount"] == 1

    # Check claims subcollection
    claims = fs.list_claims(v_id, owner_id=user_id)
    assert len(claims) == 1
    assert claims[0]["verdict"] == "SUPPORTED"
    assert len(claims[0]["supportingPassages"]) == 1

    # Check sources subcollection
    sources, _, _, _ = fs.list_sources(v_id, owner_id=user_id)
    assert len(sources) == 1
    assert sources[0]["url"] == "https://nasa.gov/chemistry/water"


@pytest.mark.asyncio
async def test_worker_failed_job_path():
    fs = FirestoreService.get_instance()
    v_id = "v-fail-test"
    j_id = "j-fail-test"
    user_id = "user-a-123"

    fs.create_verification({"id": v_id, "ownerId": user_id, "text": "Water boils at 100 degrees Celsius."})
    fs.create_job({"jobId": j_id, "verificationId": v_id, "ownerId": user_id, "status": "QUEUED"})

    fake_llm = FakeLLM(
        response_queue=[
            json.dumps({
                "claims": [
                    {
                        "claim": "Water boils at 100 degrees Celsius.",
                        "original_span": "Water boils at 100 degrees Celsius.",
                        "category": "scientific",
                        "checkable": True,
                    }
                ]
            }),
            json.dumps({
                "rewritten_claim": "Water boils at 100 degrees Celsius.",
                "resolved_entities": [],
                "resolution_notes": "Self contained",
            }),
        ]
    )

    class FailingRetrieval(RetrievalOrchestrator):
        async def retrieve_for_query(self, query: str, limit_per_provider: int = 2):
            raise RuntimeError("Evidence retrieval network failure")

    await run_verification_job_async(
        job_id=j_id,
        verification_id=v_id,
        user_id=user_id,
        text="Water boils at 100 degrees Celsius.",
        llm=fake_llm,
        retrieval=FailingRetrieval(),
    )

    job = fs.get_job(j_id, owner_id=user_id)
    assert job["status"] == "FAILED"
    assert "Evidence retrieval network failure" in job["errorMessage"]

    verif = fs.get_verification(v_id, owner_id=user_id)
    assert verif["status"] == "FAILED"
    assert "Evidence retrieval network failure" in verif["errorMessage"]


def test_get_my_analytics_computed_real(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a
    fs = FirestoreService.get_instance()

    # Create multiple verifications with known counts
    fs.create_verification({
        "id": "v-stat-1",
        "ownerId": user_a.uid,
        "text": "Report 1",
        "supportedCount": 3,
        "contradictedCount": 1,
        "unsupportedCount": 0,
        "saved": True,
        "type": "text",
    })
    fs.create_verification({
        "id": "v-stat-2",
        "ownerId": user_a.uid,
        "text": "Report 2",
        "supportedCount": 1,
        "contradictedCount": 0,
        "unsupportedCount": 1,
        "saved": False,
        "type": "document",
    })

    resp = client.get("/api/v1/analytics/me")
    assert resp.status_code == 200
    data = resp.json()
    assert data["totalVerifications"] == 2
    assert data["totalClaimsVerified"] == 6
    assert data["supportedCount"] == 4
    assert data["contradictedCount"] == 1
    assert data["unsupportedCount"] == 1
    assert data["supportedPercentage"] == 66.7
    assert data["documentsVerified"] == 1
    assert data["savedReportsCount"] == 1


def test_list_verifications_type_filter(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a
    fs = FirestoreService.get_instance()

    fs.create_verification({
        "id": "v-text-1",
        "ownerId": user_a.uid,
        "text": "Sample text verification",
        "type": "text",
    })
    fs.create_verification({
        "id": "v-doc-1",
        "ownerId": user_a.uid,
        "text": "Sample document verification",
        "type": "document",
    })

    resp = client.get("/api/v1/verifications?type=document")
    assert resp.status_code == 200
    data = resp.json()
    assert data["total"] == 1
    assert data["items"][0]["id"] == "v-doc-1"

