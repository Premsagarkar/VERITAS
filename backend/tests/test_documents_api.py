import io
import docx
import pytest
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.main import app
from backend.app.services.firestore_service import FirestoreService
from PIL import Image
from reportlab.pdfgen import canvas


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


def create_sample_pdf(text: str = "Quantum computing relies on qubits.") -> bytes:
    buffer = io.BytesIO()
    c = canvas.Canvas(buffer)
    c.drawString(100, 750, text)
    c.save()
    return buffer.getvalue()


def create_sample_docx(text: str = "James Webb Space Telescope launched in 2021.") -> bytes:
    doc = docx.Document()
    doc.add_paragraph(text)
    buffer = io.BytesIO()
    doc.save(buffer)
    return buffer.getvalue()


def create_sample_image() -> bytes:
    img = Image.new("RGB", (200, 100), color=(255, 255, 255))
    buffer = io.BytesIO()
    img.save(buffer, format="PNG")
    return buffer.getvalue()


def test_upload_txt_success(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a

    txt_content = b"Water boils at 100 degrees Celsius at sea level."
    files = {"file": ("report.txt", txt_content, "text/plain")}
    data = {"title": "Thermodynamics Text"}

    resp = client.post("/api/v1/documents", files=files, data=data)
    assert resp.status_code == 202
    res_data = resp.json()
    assert "verificationId" in res_data
    assert "jobId" in res_data

    # Check Firestore verification document
    fs = FirestoreService.get_instance()
    verif = fs.get_verification(res_data["verificationId"], owner_id=user_a.uid)
    assert verif is not None
    assert verif["title"] == "Thermodynamics Text"
    assert "Water boils" in verif["text"]
    assert verif["type"] == "text"


def test_upload_pdf_success(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a

    pdf_bytes = create_sample_pdf("The speed of light in vacuum is approximately 300000 km per second.")
    files = {"file": ("physics_paper.pdf", pdf_bytes, "application/pdf")}

    resp = client.post("/api/v1/documents", files=files)
    assert resp.status_code == 202
    res_data = resp.json()

    fs = FirestoreService.get_instance()
    verif = fs.get_verification(res_data["verificationId"], owner_id=user_a.uid)
    assert verif is not None
    assert "speed of light" in verif["text"]
    assert verif["type"] == "document"


def test_upload_docx_success(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a

    docx_bytes = create_sample_docx("DNA consists of two polynucleotide chains forming a double helix.")
    files = {"file": ("genetics.docx", docx_bytes, "application/vnd.openxmlformats-officedocument.wordprocessingml.document")}

    resp = client.post("/api/v1/documents", files=files)
    assert resp.status_code == 202
    res_data = resp.json()

    fs = FirestoreService.get_instance()
    verif = fs.get_verification(res_data["verificationId"], owner_id=user_a.uid)
    assert verif is not None
    assert "double helix" in verif["text"]
    assert verif["type"] == "document"


def test_upload_spoofed_extension_rejected(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a

    # Plain text content with fake .pdf extension
    fake_pdf = b"This is plain text pretending to be a PDF without magic header."
    files = {"file": ("spoofed.pdf", fake_pdf, "application/pdf")}

    resp = client.post("/api/v1/documents", files=files)
    assert resp.status_code == 422
    data = resp.json()
    assert "not a valid PDF" in str(data)


def test_upload_corrupt_pdf_rejected(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a

    corrupt_pdf = b"%PDF-1.4\nCorrupt trailer and broken binary stream <<>>"
    files = {"file": ("corrupt.pdf", corrupt_pdf, "application/pdf")}

    resp = client.post("/api/v1/documents", files=files)
    assert resp.status_code == 422
    data = resp.json()
    assert "PDF" in str(data)


def test_upload_oversized_file_rejected(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a

    oversized_content = b"A" * (11 * 1024 * 1024)  # 11 MB
    files = {"file": ("huge.txt", oversized_content, "text/plain")}

    resp = client.post("/api/v1/documents", files=files)
    assert resp.status_code == 422
    data = resp.json()
    assert "exceeds maximum allowed limit" in str(data)


def test_upload_path_traversal_filename_safe(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a

    txt_content = b"Path traversal filename test content."
    files = {"file": ("../../../../etc/passwd.txt", txt_content, "text/plain")}

    resp = client.post("/api/v1/documents", files=files)
    assert resp.status_code == 202


def test_ocr_screenshot_success(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a

    img_bytes = create_sample_image()
    files = {"file": ("screenshot_ai.png", img_bytes, "image/png")}

    resp = client.post("/api/v1/screenshots/ocr", files=files)
    assert resp.status_code == 200
    data = resp.json()
    assert "extractedText" in data
    assert data["imageWidth"] == 200
    assert data["imageHeight"] == 100


def test_ocr_invalid_image_rejected(client, user_a):
    app.dependency_overrides[get_current_user] = lambda: user_a

    invalid_bytes = b"Not an image stream"
    files = {"file": ("fake_image.png", invalid_bytes, "image/png")}

    resp = client.post("/api/v1/screenshots/ocr", files=files)
    assert resp.status_code == 422
    data = resp.json()
    assert "Invalid image format" in str(data)
