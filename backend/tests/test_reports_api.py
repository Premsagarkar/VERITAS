import io
import pypdf
import pytest
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.main import app
from backend.app.services.firestore_service import FirestoreService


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


@pytest.fixture
def seeded_verification(user_a):
    fs = FirestoreService.get_instance()
    v_id = "v-export-test-101"
    fs.create_verification({
        "id": v_id,
        "ownerId": user_a.uid,
        "title": "Quantum Mechanics & Superposition",
        "text": "Quantum superposition enables qubits to exist in multiple states simultaneously. Classical computers use bits.",
        "status": "COMPLETED",
        "verdict": "SUPPORTED",
        "confidenceScore": 0.96,
        "claimCount": 2,
        "supportedCount": 2,
        "contradictedCount": 0,
        "unsupportedCount": 0,
        "evidenceCoverage": 100.0,
        "conflict": True,
        "temporal": False,
        "saved": True,
    })

    fs.add_claim(v_id, {
        "id": "CLM-001",
        "originalClaim": "Quantum superposition enables qubits to exist in multiple states simultaneously.",
        "resolvedClaim": "Quantum superposition in quantum computing allows qubits to represent coherent superpositions of state 0 and 1.",
        "verdict": "SUPPORTED",
        "confidenceScore": 0.98,
        "explanation": "Corroborated by standard quantum information textbooks and IBM Quantum documentation.",
        "temporal": {"outdatedFlag": False},
        "supportingPassages": [
            {
                "sourceName": "IBM Quantum Computing Docs",
                "title": "Qubit States & Superposition",
                "url": "https://quantum.ibm.com/docs/superposition",
                "sourceType": "Industry / Primary Science",
                "publishedDate": "2024-01-15",
                "quote": "A qubit can be in a state |0>, |1>, or a linear combination of both states.",
            }
        ],
        "contradictingPassages": [],
    })

    fs.add_source(v_id, {
        "id": "SRC-001",
        "sourceName": "IBM Quantum Computing Docs",
        "title": "Qubit States & Superposition",
        "url": "https://quantum.ibm.com/docs/superposition",
        "provider": "web",
        "sourceType": "Industry / Primary Science",
        "qualityScore": 0.95,
        "authorityScore": 0.94,
    })

    return v_id


def test_export_report_pdf(client, user_a, seeded_verification):
    app.dependency_overrides[get_current_user] = lambda: user_a

    resp = client.get(f"/api/v1/reports/{seeded_verification}/pdf")
    assert resp.status_code == 200
    assert resp.headers["content-type"] == "application/pdf"
    assert "attachment; filename=" in resp.headers["content-disposition"]

    # Parse and extract text using pypdf
    pdf_reader = pypdf.PdfReader(io.BytesIO(resp.content))
    assert len(pdf_reader.pages) >= 1

    full_text = ""
    for page in pdf_reader.pages:
        full_text += page.extract_text() or ""

    assert "VERITAS" in full_text
    assert "VERIFICATION REPORT" in full_text
    assert "SUPPORTED" in full_text
    assert "CLM-001" in full_text
    assert "Quantum" in full_text
    assert "IBM Quantum" in full_text


def test_export_report_json(client, user_a, seeded_verification):
    app.dependency_overrides[get_current_user] = lambda: user_a

    resp = client.get(f"/api/v1/reports/{seeded_verification}/json")
    assert resp.status_code == 200
    data = resp.json()

    assert data["version"] == "1.0"
    assert "exportedAt" in data
    assert data["verification"]["id"] == seeded_verification
    assert data["verification"]["verdict"] == "SUPPORTED"
    assert len(data["claims"]) == 1
    assert data["claims"][0]["id"] == "CLM-001"
    assert len(data["sources"]) == 1


def test_export_report_csv_safe_against_injection(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a
    fs = FirestoreService.get_instance()
    v_id = "v-injection-test"

    # Seed malicious formulas: =cmd|' /C calc'!A0, +1+1, -5, @SUM(A1)
    fs.create_verification({
        "id": v_id,
        "ownerId": user_a.uid,
        "text": "=cmd|' /C calc'!A0 malicious payload",
        "status": "COMPLETED",
        "verdict": "SUPPORTED",
    })

    fs.add_claim(v_id, {
        "id": "CLM-001",
        "originalClaim": "=1+1 formula test",
        "resolvedClaim": "+SUM(A1:A10) formula test",
        "verdict": "SUPPORTED",
        "confidenceScore": 0.9,
        "explanation": "@dangerous_at_symbol explanation",
        "supportingPassages": [
            {
                "sourceName": "-hyphen_source",
                "title": "=HYPERLINK(\"http://evil.com\")",
                "url": "https://example.com",
                "sourceType": "Web",
                "quote": "\tTabbed text quote",
            }
        ],
    })

    resp = client.get(f"/api/v1/reports/{v_id}/csv")
    assert resp.status_code == 200
    csv_text = resp.text

    # Verify that cells starting with =, +, -, @, \t are escaped with single quote
    assert "'=1+1 formula test" in csv_text
    assert "'+SUM(A1:A10) formula test" in csv_text
    assert "'@dangerous_at_symbol explanation" in csv_text
    assert "'-hyphen_source" in csv_text
    assert "'=HYPERLINK" in csv_text


def test_export_report_ownership_enforcement(client, user_a, user_b, seeded_verification):
    # User B should NOT be able to access User A's report
    app.dependency_overrides[get_current_user] = lambda: user_b

    resp_pdf = client.get(f"/api/v1/reports/{seeded_verification}/pdf")
    assert resp_pdf.status_code == 404

    resp_json = client.get(f"/api/v1/reports/{seeded_verification}/json")
    assert resp_json.status_code == 404

    resp_csv = client.get(f"/api/v1/reports/{seeded_verification}/csv")
    assert resp_csv.status_code == 404
