import io
import zipfile

import docx
import pytest
from reportlab.pdfgen import canvas

from backend.app.core.exceptions import ValidationException
from backend.app.services.document_citation_mapper import DocumentCitationMapper
from backend.app.services.document_processor import DocumentProcessor
from backend.app.verification.models import ExtractedClaim


def _make_pdf(pages: list[str], repeated_header: str = "") -> bytes:
    buf = io.BytesIO()
    c = canvas.Canvas(buf)
    for page_text in pages:
        y = 780
        if repeated_header:
            c.drawString(72, y, repeated_header)
            y -= 24
        for line in page_text.splitlines():
            c.drawString(72, y, line)
            y -= 18
        c.showPage()
    c.save()
    return buf.getvalue()


def _make_docx(paragraphs: list[str], table_rows: list[list[str]] | None = None) -> bytes:
    doc = docx.Document()
    for p in paragraphs:
        doc.add_paragraph(p)
    if table_rows:
        tbl = doc.add_table(rows=len(table_rows), cols=len(table_rows[0]))
        for r_idx, row in enumerate(table_rows):
            for c_idx, val in enumerate(row):
                tbl.cell(r_idx, c_idx).text = val
    buf = io.BytesIO()
    doc.save(buf)
    return buf.getvalue()


def test_pdf_structured_extraction_strips_repeated_headers_and_preserves_pages():
    pdf_bytes = _make_pdf(
        [
            "Jupiter is the largest planet in our solar system [1].",
            "Water boils at 100 degrees Celsius at sea level [2].",
            "References\n[1] NASA Solar System Guide. doi:10.1088/2058-7058/24/09/12\n[2] NIST Steam Tables. https://www.nist.gov/water",
        ],
        repeated_header="VERITAS Journal Header 2026",
    )
    structured = DocumentProcessor.extract_structured_document("paper.pdf", pdf_bytes)
    assert structured.page_count == 3
    assert "VERITAS Journal Header 2026" not in structured.full_text
    assert "10.1088/2058-7058/24/09/12" in structured.dois
    assert "https://www.nist.gov/water" in structured.urls
    assert any(seg.page_number == 2 for seg in structured.segments)


def test_docx_extraction_tables_and_zip_bomb_protection():
    docx_bytes = _make_docx(
        [
            "Antibiotics do not cure viral infections [1].",
            "References",
            "[1] Primary Health Care Study. 10.7748/phc.20.10.5.s6",
        ],
        table_rows=[["Metric", "Value"], ["Boiling Point", "100 C"]],
    )
    structured = DocumentProcessor.extract_structured_document("report.docx", docx_bytes)
    assert "Antibiotics do not cure viral infections" in structured.full_text
    assert "Boiling Point | 100 C" in structured.full_text
    assert "10.7748/phc.20.10.5.s6" in structured.dois

    # Corrupt / non-PDF spoofing
    with pytest.raises(ValidationException):
        DocumentProcessor.extract_structured_document("fake.pdf", b"NOT A REAL PDF")

    # ZIP bomb simulation: >50 MB uncompressed XML in DOCX
    bomb_buf = io.BytesIO()
    with zipfile.ZipFile(bomb_buf, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        zf.writestr("word/document.xml", b"<w:document>" + b"A" * (51 * 1024 * 1024) + b"</w:document>")
    with pytest.raises(ValidationException, match="ZIP bomb"):
        DocumentProcessor.extract_structured_document("bomb.docx", bomb_buf.getvalue())


@pytest.mark.asyncio
async def test_document_citation_mapper_links_claims_to_pages_and_refs():
    pdf_bytes = _make_pdf(
        [
            "Jupiter is the largest planet in our solar system [1].",
            "Unverified personal observation without citation.",
            "References\n[1] Juno Mission Overview. 10.1088/2058-7058/24/09/12",
        ]
    )
    doc = DocumentProcessor.extract_structured_document("astronomy.pdf", pdf_bytes)
    claims = [
        ExtractedClaim(
            id="CLM-001",
            original_claim="Jupiter is the largest planet in our solar system [1].",
            rewritten_claim="Jupiter is the largest planet in our solar system.",
            start_offset=0,
            end_offset=54,
        ),
        ExtractedClaim(
            id="CLM-002",
            original_claim="Unverified personal observation without citation.",
            rewritten_claim="Unverified personal observation without citation.",
            start_offset=55,
            end_offset=102,
        ),
    ]
    mapper = DocumentCitationMapper(citation_service=None)
    summary = await mapper.map_and_verify_claims(doc, claims, verify_online=False)

    assert summary["pageCount"] == 3
    assert summary["referencesCount"] == 1
    c1 = summary["claimMappings"]["CLM-001"]
    c2 = summary["claimMappings"]["CLM-002"]
    assert c1["page_number"] == 1
    assert "[1]" in c1["citation_markers"]
    assert c1["matched_refs"][0]["doi"] == "10.1088/2058-7058/24/09/12"
    assert c2["page_number"] == 2
    assert c2["citation_status"] == "UNCITED"


def test_two_column_pdf_extraction_preserves_column_reading_order():
    buf = io.BytesIO()
    c = canvas.Canvas(buf)
    # Full-width title
    c.drawString(160, 770, "Two Column Research Paper")
    # Left column (x=50..260)
    c.drawString(50, 720, "Left column line one explains")
    c.drawString(50, 700, "the primary astronomical hypothesis.")
    c.drawString(50, 680, "Left column line three concludes.")
    c.drawString(50, 660, "Left column line four details.")
    # Right column (x=330..560)
    c.drawString(330, 720, "Right column line one presents")
    c.drawString(330, 700, "the independent verification data.")
    c.drawString(330, 680, "Right column line three summarizes.")
    c.drawString(330, 660, "Right column line four appendix.")
    c.showPage()
    c.save()

    structured = DocumentProcessor.extract_structured_document("twocol.pdf", buf.getvalue())
    assert structured.layout_mode == "two-column"
    left_pos = structured.full_text.find("Left column line four")
    right_pos = structured.full_text.find("Right column line one")
    assert left_pos != -1 and right_pos != -1
    assert left_pos < right_pos


def test_scanned_pdf_honest_ocr_reporting_when_tesseract_unavailable(monkeypatch):
    from PIL import Image
    from reportlab.lib.utils import ImageReader

    img = Image.new("RGB", (200, 80), color=(255, 255, 255))
    img_buf = io.BytesIO()
    img.save(img_buf, format="PNG")
    img_buf.seek(0)

    pdf_buf = io.BytesIO()
    c = canvas.Canvas(pdf_buf)
    c.drawImage(ImageReader(img_buf), 72, 600, width=200, height=80)
    c.showPage()
    c.save()

    monkeypatch.setattr("backend.app.services.document_processor._is_rapidocr_available", lambda: False)
    monkeypatch.setattr("backend.app.services.document_processor._is_tesseract_available", lambda: False)
    with pytest.raises(ValidationException, match="no OCR engine is available"):
        DocumentProcessor.extract_structured_document("scanned.pdf", pdf_buf.getvalue())


@pytest.mark.asyncio
async def test_citation_mapper_edge_cases_and_ssrf_guard():
    from backend.app.services.citation_service import is_host_allowed

    # SSRF guard checks
    assert is_host_allowed("https://127.0.0.1/secret") is False
    assert is_host_allowed("https://169.254.169.254/latest/meta-data") is False
    assert is_host_allowed("file:///etc/passwd") is False

    pdf_bytes = _make_pdf(
        [
            "Claim A uses range citations [1-2]. Claim B uses author-year (Smith et al., 2021).",
            "Claim C shares ref one [1] while Claim D points to missing ref [9].",
            "References\n"
            "[1] Smith et al. (2021) Solar System Review. doi:10.1000/valid-one\n"
            "[2] Jones (2022) Boiling Point Study. https://example.org/study2",
        ]
    )
    doc = DocumentProcessor.extract_structured_document("edges.pdf", pdf_bytes)
    claims = [
        ExtractedClaim(id="C1", original_claim="Claim A uses range citations [1-2].", rewritten_claim="Claim A uses range citations.", start_offset=0, end_offset=35),
        ExtractedClaim(id="C2", original_claim="Claim B uses author-year (Smith et al., 2021).", rewritten_claim="Claim B uses author-year.", start_offset=36, end_offset=82),
        ExtractedClaim(id="C3", original_claim="Claim C shares ref one [1].", rewritten_claim="Claim C shares ref one.", start_offset=83, end_offset=110),
        ExtractedClaim(id="C4", original_claim="Claim D points to missing ref [9].", rewritten_claim="Claim D points to missing ref.", start_offset=111, end_offset=145),
    ]
    mapper = DocumentCitationMapper(citation_service=None)
    summary = await mapper.map_and_verify_claims(doc, claims, verify_online=False)

    assert "[1]" in summary["claimMappings"]["C1"]["citation_markers"]
    assert "[2]" in summary["claimMappings"]["C1"]["citation_markers"]
    assert len(summary["claimMappings"]["C1"]["matched_refs"]) == 2
    assert summary["claimMappings"]["C2"]["matched_refs"][0]["ref_id"] == "1"
    assert summary["claimMappings"]["C3"]["matched_refs"][0]["ref_id"] == "1"
    assert summary["claimMappings"]["C4"]["citation_status"] == "MISSING_REFERENCE"
    assert summary["invalidReferences"] == 1
    assert summary["validReferences"] == 0


@pytest.mark.asyncio
async def test_two_column_multiline_bibliography_and_doi_normalization():
    from backend.app.services.document_processor import normalize_doi, normalize_url

    assert normalize_doi("https://doi.org/10.1088/2058-7058/24/09/12.") == "10.1088/2058-7058/24/09/12"
    assert normalize_doi("http://dx.doi.org/10.7748/phc.20.10.5.s6,") == "10.7748/phc.20.10.5.s6"
    assert normalize_url("https://en.wikipedia.org/wiki/Jupiter).") == "https://en.wikipedia.org/wiki/Jupiter"

    buf = io.BytesIO()
    c = canvas.Canvas(buf)
    c.drawString(50, 740, "Jupiter is the largest planet [1].")
    c.drawString(50, 720, "Earth orbits the Sun [2].")
    c.drawString(50, 700, "Water freezes at 0 C [3].")
    c.drawString(330, 740, "Antibiotics treat bacteria [4].")
    c.drawString(330, 720, "Antibiotics do not treat colds [5].")
    c.drawString(330, 700, "Mars is the fourth planet [6].")
    c.drawString(330, 680, "Venus is hotter than Mercury [7].")
    c.showPage()
    c.drawString(72, 760, "6. References")
    c.drawString(72, 740, "[1] Juno Mission Overview.")
    c.drawString(90, 724, "https://doi.org/10.1088/2058-7058/24/09/12.")
    c.drawString(72, 704, "[2] Earth Orbit Study.")
    c.drawString(90, 688, "http://dx.doi.org/10.1177/0963662514554354.")
    c.drawString(72, 668, "[3] NIST Water Data. https://www.nist.gov/water.")
    c.drawString(72, 648, "[4] Fleming et al. (2020) Antibiotics.")
    c.drawString(72, 628, "[5] PHC Guidance. doi:10.7748/phc.20.10.5.s6")
    c.drawString(72, 608, "[6] NASA Mars Fact Sheet. https://science.nasa.gov/mars/")
    c.drawString(72, 588, "[7] NASA Venus Fact Sheet. https://science.nasa.gov/venus/")
    c.showPage()
    c.save()

    doc = DocumentProcessor.extract_structured_document("twocol_7refs.pdf", buf.getvalue())
    bib = DocumentCitationMapper.parse_bibliography(doc)
    assert len(bib) == 7
    assert bib[0].doi == "10.1088/2058-7058/24/09/12"
    assert bib[1].doi == "10.1177/0963662514554354"
    assert bib[2].url == "https://www.nist.gov/water"
    assert bib[4].doi == "10.7748/phc.20.10.5.s6"
    assert bib[5].url == "https://science.nasa.gov/mars/"

    claims = [
        ExtractedClaim(id=f"C{i}", original_claim=txt, rewritten_claim=txt, start_offset=0, end_offset=len(txt))
        for i, txt in enumerate(
            [
                "Jupiter is the largest planet [1].",
                "Earth orbits the Sun [2].",
                "Water freezes at 0 C [3].",
                "Antibiotics treat bacteria [4].",
                "Antibiotics do not treat colds [5].",
                "Mars is the fourth planet [6].",
                "Venus is hotter than Mercury [7].",
            ],
            start=1,
        )
    ]
    mapper = DocumentCitationMapper(citation_service=None)
    summary = await mapper.map_and_verify_claims(doc, claims, verify_online=False)
    assert summary["referencesCount"] == 7
    assert summary["claimMappings"]["C1"]["matched_refs"][0]["doi"] == "10.1088/2058-7058/24/09/12"
    assert summary["claimMappings"]["C4"]["citation_status"] == "REQUIRES_REVIEW"
