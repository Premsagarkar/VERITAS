import io
import os
from unittest.mock import AsyncMock, MagicMock

import pypdf
import pytest
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from reportlab.lib.utils import ImageReader
from reportlab.pdfgen import canvas

from backend.app.core.exceptions import ValidationException
from backend.app.schemas.citation import CitationVerdictEnum, CitationVerifyResponse
from backend.app.services.document_citation_mapper import DocumentCitationMapper
from backend.app.services.document_processor import MAX_PDF_PAGES, DocumentProcessor
from backend.app.verification.models import ExtractedClaim


def _get_font(size: int = 24):
    for candidate in (
        r"C:\Windows\Fonts\arial.ttf",
        r"C:\Windows\Fonts\calibri.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ):
        if os.path.exists(candidate):
            return ImageFont.truetype(candidate, size=size)
    return ImageFont.load_default()


def _make_text_pdf(pages: list[str], repeated_header: str = "") -> bytes:
    buf = io.BytesIO()
    c = canvas.Canvas(buf)
    for pt in pages:
        y = 780
        if repeated_header:
            c.drawString(72, y, repeated_header)
            y -= 24
        for ln in pt.splitlines():
            c.drawString(72, y, ln)
            y -= 18
        c.showPage()
    c.save()
    return buf.getvalue()


def _make_scanned_page_image(text: str, size=(900, 220), font_size=26, rotate_deg=0, blur=0.0) -> io.BytesIO:
    img = Image.new("RGB", size, color="white")
    draw = ImageDraw.Draw(img)
    draw.text((32, 60), text, fill="black", font=_get_font(font_size))
    if blur > 0:
        img = img.filter(ImageFilter.GaussianBlur(radius=blur))
    if rotate_deg:
        img = img.rotate(rotate_deg, expand=True)
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    buf.seek(0)
    return buf


def test_universal_pdf_corpus_text_layout_math_unicode_and_limits():
    # 1. Simple 1-page PDF
    p1 = _make_text_pdf(["Jupiter is the largest planet in our solar system."])
    d1 = DocumentProcessor.extract_structured_document("onepage.pdf", p1)
    assert d1.page_count == 1
    assert d1.extraction_ms >= 0
    assert d1.page_quality_scores[1] > 0.5

    # 2. Long multi-page PDF (12 pages) with repeated header stripped
    p12 = _make_text_pdf(
        [f"Page {i} discusses planetary science findings." for i in range(1, 13)],
        repeated_header="CONFIDENTIAL LAB REPORT 2026",
    )
    d12 = DocumentProcessor.extract_structured_document("long12.pdf", p12)
    assert d12.page_count == 12
    assert "CONFIDENTIAL LAB REPORT 2026" not in d12.full_text

    # 3. Math & Unicode NFKC normalization
    from backend.app.services.document_processor import _normalize_unicode_text

    assert _normalize_unicode_text("ﬁnal ﬂow") == "final flow"
    math_pdf = _make_text_pdf(["Water boils at 100°C ± 0.1°C; café résumé."])
    dm = DocumentProcessor.extract_structured_document("math_unicode.pdf", math_pdf)
    assert "100°C" in dm.full_text or "100" in dm.full_text
    assert "café résumé" in dm.full_text

    # 4. Corrupted, Empty, Encrypted, Oversized page-limit PDFs
    with pytest.raises(ValidationException):
        DocumentProcessor.extract_structured_document("corrupt.pdf", b"%PDF-1.7\ngarbage")

    with pytest.raises(ValidationException):
        DocumentProcessor.extract_structured_document("empty.pdf", b"")

    enc_writer = pypdf.PdfWriter()
    enc_writer.add_blank_page(width=200, height=200)
    enc_writer.encrypt("secret123")
    enc_buf = io.BytesIO()
    enc_writer.write(enc_buf)
    with pytest.raises(ValidationException, match="encrypted"):
        DocumentProcessor.extract_structured_document("locked.pdf", enc_buf.getvalue())

    many_writer = pypdf.PdfWriter()
    for _ in range(MAX_PDF_PAGES + 1):
        many_writer.add_blank_page(width=100, height=100)
    many_buf = io.BytesIO()
    many_writer.write(many_buf)
    with pytest.raises(ValidationException, match="page limit"):
        DocumentProcessor.extract_structured_document("toomany.pdf", many_buf.getvalue())


def test_universal_pdf_corpus_scanned_mixed_rotated_and_low_quality():
    # 5. Pure scanned PDF via pypdfium2 + RapidOCR
    scan_buf = io.BytesIO()
    c = canvas.Canvas(scan_buf)
    c.drawImage(
        ImageReader(_make_scanned_page_image("Water boils at 100 degrees Celsius.")),
        40,
        500,
        width=480,
        height=120,
    )
    c.showPage()
    c.save()
    d_scan = DocumentProcessor.extract_structured_document("scanned.pdf", scan_buf.getvalue())
    assert d_scan.ocr_used is True
    assert "water boils" in d_scan.full_text.lower()
    assert any(seg.extraction_method == "rapidocr" for seg in d_scan.segments)

    # 6. Mixed text + scanned page PDF
    mix_buf = io.BytesIO()
    c2 = canvas.Canvas(mix_buf)
    c2.drawString(72, 720, "Page one has selectable digital text about Jupiter.")
    c2.showPage()
    c2.drawImage(
        ImageReader(_make_scanned_page_image("Page two is a scanned image about Mars.")),
        40,
        500,
        width=480,
        height=120,
    )
    c2.showPage()
    c2.save()
    d_mix = DocumentProcessor.extract_structured_document("mixed.pdf", mix_buf.getvalue())
    assert d_mix.page_count == 2
    assert d_mix.ocr_used is True
    assert "jupiter" in d_mix.full_text.lower()
    assert "mars" in d_mix.full_text.lower()

    # 7. Rotated (90 deg) & low-quality blurry scanned page
    rot_buf = io.BytesIO()
    c3 = canvas.Canvas(rot_buf)
    c3.drawImage(
        ImageReader(
            _make_scanned_page_image(
                "Antibiotics do not cure viruses.",
                rotate_deg=90,
                blur=0.5,
            )
        ),
        120,
        200,
        width=180,
        height=460,
    )
    c3.showPage()
    c3.save()
    d_rot = DocumentProcessor.extract_structured_document("rotated_scan.pdf", rot_buf.getvalue())
    assert d_rot.ocr_used is True
    assert "antibiotics" in d_rot.full_text.lower()


@pytest.mark.asyncio
async def test_universal_pdf_corpus_three_dimension_citation_mapping():
    pdf_bytes = _make_text_pdf(
        [
            "Jupiter is the largest planet [1]. Claim two has mismatched ref [2].",
            "Claim three is uncited on its own page.",
            "References\n[1] Juno Study. doi:10.1088/2058-7058/24/09/12\n[2] Mismatched. doi:10.1000/mismatch",
        ]
    )
    doc = DocumentProcessor.extract_structured_document("corpus_cites.pdf", pdf_bytes)
    assert "Juno Study" not in (doc.claim_extraction_text or "")

    mock_cs = MagicMock()
    mock_cs.verify_citation = AsyncMock(
        side_effect=[
            CitationVerifyResponse(
                verdict=CitationVerdictEnum.CITATION_SUPPORTS,
                confidenceScore=0.95,
                claim="Jupiter is the largest planet.",
                citation="10.1088/2058-7058/24/09/12",
                resolvedSourceUrl="https://doi.org/10.1088/2058-7058/24/09/12",
                accessStatus="OPEN",
                metadataMismatch=False,
                explanation="Supported.",
                stance="supports",
            ),
            CitationVerifyResponse(
                verdict=CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT,
                confidenceScore=0.85,
                claim="Claim two has mismatched ref.",
                citation="10.1000/mismatch",
                resolvedSourceUrl="https://doi.org/10.1000/mismatch",
                accessStatus="OPEN",
                metadataMismatch=True,
                explanation="DOI mismatch.",
                stance="neutral",
            ),
        ]
    )

    claims = [
        ExtractedClaim(id="C1", original_claim="Jupiter is the largest planet [1].", rewritten_claim="Jupiter is the largest planet.", start_offset=0, end_offset=35),
        ExtractedClaim(id="C2", original_claim="Claim two has mismatched ref [2].", rewritten_claim="Claim two has mismatched ref.", start_offset=36, end_offset=70),
        ExtractedClaim(id="C3", original_claim="Claim three is uncited.", rewritten_claim="Claim three is uncited.", start_offset=71, end_offset=95),
    ]
    mapper = DocumentCitationMapper(citation_service=mock_cs)
    summary = await mapper.map_and_verify_claims(doc, claims, verify_online=True)

    assert summary["claimMappings"]["C1"]["citation_status"] == "DIRECT_SUPPORT"
    assert summary["claimMappings"]["C1"]["source_availability"] == "VALID_ACCESSIBLE"
    assert summary["claimMappings"]["C2"]["citation_status"] == "MISMATCHED_CITATION"
    assert summary["claimMappings"]["C2"]["source_availability"] == "METADATA_MISMATCH"
    assert summary["claimMappings"]["C3"]["citation_status"] == "UNCITED"
    assert summary["claimMappings"]["C3"]["source_availability"] == "NOT_APPLICABLE"


def test_universal_pdf_three_column_layout():
    """Verify 3-column PDF pages are detected and read column-by-column."""
    import pypdf

    # Build a minimal valid 1-page PDF with 3 distinct x-columns using raw PDF content stream
    col1 = ["ColOneAlpha", "ColOneBeta", "ColOneGamma", "ColOneDelta", "ColOneEpsilon", "ColOneZeta", "ColOneEta"]
    col2 = ["ColTwoAlpha", "ColTwoBeta", "ColTwoGamma", "ColTwoDelta", "ColTwoEpsilon", "ColTwoZeta", "ColTwoEta"]
    col3 = ["ColThreeAlpha", "ColThreeBeta", "ColThreeGamma", "ColThreeDelta", "ColThreeEpsilon", "ColThreeZeta", "ColThreeEta"]

    stream_lines = ["BT", "/F1 10 Tf"]
    for idx, word in enumerate(col1):
        stream_lines.append(f"1 0 0 1 40 {720 - idx * 20} Tm ({word}) Tj")
    for idx, word in enumerate(col2):
        stream_lines.append(f"1 0 0 1 240 {720 - idx * 20} Tm ({word}) Tj")
    for idx, word in enumerate(col3):
        stream_lines.append(f"1 0 0 1 440 {720 - idx * 20} Tm ({word}) Tj")
    stream_lines.append("ET")
    stream_bytes = "\n".join(stream_lines).encode("latin-1")

    writer = pypdf.PdfWriter()
    page = writer.add_blank_page(width=612, height=792)
    font_dict = pypdf.generic.DictionaryObject({
        pypdf.generic.NameObject("/Type"): pypdf.generic.NameObject("/Font"),
        pypdf.generic.NameObject("/Subtype"): pypdf.generic.NameObject("/Type1"),
        pypdf.generic.NameObject("/BaseFont"): pypdf.generic.NameObject("/Helvetica"),
    })
    font_ref = writer._add_object(font_dict)
    page[pypdf.generic.NameObject("/Resources")] = pypdf.generic.DictionaryObject({
        pypdf.generic.NameObject("/Font"): pypdf.generic.DictionaryObject({
            pypdf.generic.NameObject("/F1"): font_ref,
        })
    })
    stream_obj = pypdf.generic.DecodedStreamObject()
    stream_obj.set_data(stream_bytes)
    page[pypdf.generic.NameObject("/Contents")] = writer._add_object(stream_obj)

    buf = io.BytesIO()
    writer.write(buf)
    doc = DocumentProcessor.extract_structured_document("three_col.pdf", buf.getvalue())
    assert doc.layout_mode == "three-column"
    pos1 = doc.full_text.find("ColOneZeta")
    pos2 = doc.full_text.find("ColTwoAlpha")
    pos3 = doc.full_text.find("ColThreeAlpha")
    assert 0 <= pos1 < pos2 < pos3


@pytest.mark.asyncio
async def test_universal_citation_contradicts_claim_status():
    """Verify a cited source that contradicts the claim produces CONTRADICTS_CLAIM."""
    pdf_bytes = _make_text_pdf(
        [
            "The Sun revolves around the Earth [1].",
            "References\n[1] NASA Solar System Overview. https://science.nasa.gov/sun/",
        ]
    )
    doc = DocumentProcessor.extract_structured_document("contradict.pdf", pdf_bytes)
    mock_cs = MagicMock()
    mock_cs.verify_citation = AsyncMock(
        return_value=CitationVerifyResponse(
            verdict=CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT,
            confidenceScore=0.92,
            claim="The Sun revolves around the Earth.",
            citation="https://science.nasa.gov/sun/",
            resolvedSourceUrl="https://science.nasa.gov/sun/",
            accessStatus="OPEN",
            metadataMismatch=False,
            explanation="Source states Earth revolves around the Sun.",
            stance="contradicts",
        )
    )
    claims = [
        ExtractedClaim(
            id="C1",
            original_claim="The Sun revolves around the Earth [1].",
            rewritten_claim="The Sun revolves around the Earth.",
            start_offset=0,
            end_offset=39,
        )
    ]
    mapper = DocumentCitationMapper(citation_service=mock_cs)
    summary = await mapper.map_and_verify_claims(doc, claims, verify_online=True)
    assert summary["claimMappings"]["C1"]["citation_status"] == "CONTRADICTS_CLAIM"
    assert summary["contradictedReferences"] == 1
    assert summary["noDirectSupportReferences"] == 0


def test_universal_docx_citations_and_bibliography():
    """Verify DOCX documents extract body claims separately from bibliography entries."""
    import docx

    d = docx.Document()
    d.add_paragraph("Water boils at 100 degrees Celsius at standard pressure [1].")
    d.add_paragraph("References")
    d.add_paragraph("[1] NIST Chemistry WebBook. https://webbook.nist.gov/chemistry/")
    buf = io.BytesIO()
    d.save(buf)

    structured = DocumentProcessor.extract_structured_document("sample.docx", buf.getvalue())
    assert structured.doc_type == "document"
    assert "Water boils at 100 degrees Celsius" in (structured.claim_extraction_text or "")
    assert "webbook.nist.gov" in " ".join(structured.urls)
    bib = DocumentCitationMapper.parse_bibliography(structured)
    assert len(bib) == 1
    assert bib[0].ref_id == "1"
    assert bib[0].url == "https://webbook.nist.gov/chemistry/"


def test_universal_claim_classification_and_semantic_dedup():
    """Verify predictions/opinions are filtered from factual failure and semantic duplicates merge safely."""
    from backend.app.verification.claim_extractor import (
        classify_statement_type,
        deduplicate_claims,
    )

    assert classify_statement_type("Global temperatures are projected to rise by 2°C by 2050.") == "prediction"
    assert classify_statement_type("We recommend adopting TLS 1.3 across all endpoints.") == "recommendation"
    assert classify_statement_type("TCP uses a three-way handshake.") == "factual"

    c1 = ExtractedClaim(
        id="CLM-001",
        original_claim="TCP uses a three-way handshake to establish a connection.",
        rewritten_claim="TCP uses a three-way handshake to establish a connection.",
        start_offset=0,
        end_offset=58,
    )
    c2 = ExtractedClaim(
        id="CLM-002",
        original_claim="Transmission Control Protocol establishes a connection using a three-way handshake.",
        rewritten_claim="Transmission Control Protocol establishes a connection using a three-way handshake.",
        start_offset=60,
        end_offset=143,
    )
    c3 = ExtractedClaim(
        id="CLM-003",
        original_claim="Water boils at 100 degrees Celsius.",
        rewritten_claim="Water boils at 100 degrees Celsius.",
        start_offset=145,
        end_offset=180,
    )
    c4 = ExtractedClaim(
        id="CLM-004",
        original_claim="Water boils at 90 degrees Celsius.",
        rewritten_claim="Water boils at 90 degrees Celsius.",
        start_offset=182,
        end_offset=216,
    )
    deduped, removed = deduplicate_claims([c1, c2, c3, c4])
    assert removed == 1
    assert len(deduped) == 3
    assert deduped[0].duplicate_count == 1
    assert len(deduped[0].duplicate_locations) == 1


@pytest.mark.asyncio
async def test_rfc_identifier_and_unique_reference_accounting():
    """Verify RFC 9293 resolves as RFC URL (not DOI) and 1 ref cited by 2 claims counts as 1 ref."""
    pdf_bytes = _make_text_pdf(
        [
            "TCP uses a three-way handshake [1]. TCP provides reliable ordered delivery [1].",
            "References\n[1] Eddy W. RFC 9293: Transmission Control Protocol (TCP). IETF, 2022.",
        ]
    )
    doc = DocumentProcessor.extract_structured_document("rfc_test.pdf", pdf_bytes)
    bib = DocumentCitationMapper.parse_bibliography(doc)
    assert len(bib) == 1
    assert bib[0].identifier_type == "rfc"
    assert bib[0].identifier_value == "RFC 9293"
    assert bib[0].url == "https://www.rfc-editor.org/rfc/rfc9293"

    mock_cs = MagicMock()
    mock_cs.verify_citation = AsyncMock(
        return_value=CitationVerifyResponse(
            verdict=CitationVerdictEnum.CITATION_SUPPORTS,
            confidenceScore=0.94,
            claim="TCP uses a three-way handshake.",
            citation="https://www.rfc-editor.org/rfc/rfc9293",
            resolvedSourceUrl="https://www.rfc-editor.org/rfc/rfc9293",
            accessStatus="OPEN",
            metadataMismatch=False,
            explanation="RFC 9293 describes the TCP three-way handshake.",
            stance="supports",
        )
    )
    claims = [
        ExtractedClaim(id="C1", original_claim="TCP uses a three-way handshake [1].", rewritten_claim="TCP uses a three-way handshake.", start_offset=0, end_offset=35),
        ExtractedClaim(id="C2", original_claim="TCP provides reliable ordered delivery [1].", rewritten_claim="TCP provides reliable ordered delivery.", start_offset=36, end_offset=78),
    ]
    mapper = DocumentCitationMapper(citation_service=mock_cs)
    summary = await mapper.map_and_verify_claims(doc, claims, verify_online=True)
    assert summary["referencesCount"] == 1
    assert summary["recognizedIdentifierCount"] == 1
    assert summary["resolvedReferencesCount"] == 1
    assert summary["validReferences"] == 1
    assert summary["invalidReferences"] == 0


def test_conflict_detector_ignores_tangential_low_directness_noise():
    """Verify tangential low-directness snippets do not trigger false conflict warnings."""
    from backend.app.verification.conflict_detector import ConflictDetector
    from backend.app.verification.models import EvidenceItem, StanceEnum

    items = [
        EvidenceItem(
            id="EV1",
            claim_id="C1",
            source_url="https://example.org/1",
            source_quality=0.92,
            directness=0.95,
            passage_text="Direct supporting evidence.",
            stance=StanceEnum.SUPPORTS,
        ),
        EvidenceItem(
            id="EV2",
            claim_id="C1",
            source_url="https://example.org/2",
            source_quality=0.88,
            directness=0.90,
            passage_text="Second direct supporting evidence.",
            stance=StanceEnum.SUPPORTS,
        ),
        EvidenceItem(
            id="EV3",
            claim_id="C1",
            source_url="https://example.org/noise",
            source_quality=0.60,
            directness=0.35,
            passage_text="Tangential snippet.",
            stance=StanceEnum.CONTRADICTS,
        ),
    ]
    res = ConflictDetector().detect_conflicts(items)
    assert res.has_conflict is False


@pytest.mark.asyncio
async def test_prose_references_word_and_wrapped_url_bibliography():
    """
    Regression test for:
    - Lowercase prose line starting with 'references. It...' must NOT start bibliography mode
    - Numbered body headings '1. Planetary science' must NOT shadow '[1]' in '5. References'
    - Mid-URL line wraps ('htt\\nps://...water-pr\\noperties') must rejoin cleanly
    - Wrapped PDF sentences must retain their inline '[1]'/'[4]' markers
    """
    pdf_bytes = _make_text_pdf(
        [
            "Abstract. This document tests tables and\n"
            "references. It is not a bibliography.\n\n"
            "1. Planetary science\n"
            "Jupiter is the largest planet in the Solar System by diameter\n"
            "and mass [1].\n\n"
            "2. Water and measurement\n"
            "At standard atmospheric pressure, pure water boils at\n"
            "approximately 100 C [2].\n\n"
            "3. References\n"
            "[1] NASA. Jupiter: Facts. https://science.nasa.gov/jupiter/facts/\n"
            "[2] USGS. Water Properties. htt\n"
            "ps://www.usgs.gov/special-topics/water-science-school/science/water-pr\n"
            "operties\n"
            "[3] Invalid ref. DOI: 10.9999/veritas-test-doi-does-not-exist",
        ]
    )
    doc = DocumentProcessor.extract_structured_document("prose_refs_wrapped.pdf", pdf_bytes)
    bib = DocumentCitationMapper.parse_bibliography(doc)
    assert len(bib) == 3
    assert bib[0].url == "https://science.nasa.gov/jupiter/facts/"
    assert bib[1].url == "https://www.usgs.gov/special-topics/water-science-school/science/water-properties"
    assert bib[2].doi == "10.9999/veritas-test-doi-does-not-exist"

    claims = [
        ExtractedClaim(
            id="C1",
            original_claim="Jupiter is the largest planet in the Solar System by diameter and mass.",
            rewritten_claim="Jupiter is the largest planet in the Solar System by diameter and mass.",
            start_offset=0,
            end_offset=60,
        ),
        ExtractedClaim(
            id="C2",
            original_claim="At standard atmospheric pressure, pure water boils at approximately 100 C.",
            rewritten_claim="At standard atmospheric pressure, pure water boils at approximately 100 C.",
            start_offset=61,
            end_offset=130,
        ),
    ]
    mapper = DocumentCitationMapper(citation_service=None)
    summary = await mapper.map_and_verify_claims(doc, claims, verify_online=False)
    assert summary["referencesCount"] == 3
    assert summary["recognizedIdentifierCount"] == 3
    assert "[1]" in summary["claimMappings"]["C1"]["citation_markers"]
    assert "[2]" in summary["claimMappings"]["C2"]["citation_markers"]
