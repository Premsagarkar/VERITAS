import io
import os
import re
import shutil
import time
import unicodedata
import uuid
import xml.etree.ElementTree as ET
import zipfile
from collections import Counter
from typing import Any, Dict, List, Optional, Tuple

import docx
import pdfplumber
import pypdf
import pytesseract
from backend.app.core.exceptions import ValidationException
from backend.app.core.logging import logger
from PIL import Image
from pydantic import BaseModel, Field

# Limits
MAX_DOCUMENT_SIZE_BYTES = 10 * 1024 * 1024       # 10 MB compressed/raw upload
MAX_DOCX_UNCOMPRESSED_BYTES = 50 * 1024 * 1024   # 50 MB ZIP-bomb guard
MAX_DOCX_ZIP_ENTRIES = 1000
MAX_PDF_PAGES = 150
MAX_IMAGE_SIZE_BYTES = 10 * 1024 * 1024          # 10 MB
MIN_SELECTABLE_CHARS_PER_PAGE = 40

DOI_REGEX = re.compile(r"\b(10\.\d{4,9}/[-._;()/:A-Za-z0-9]+)")
URL_REGEX = re.compile(r"https?://[^\s<>\]\)\"']+")


def normalize_doi(raw: Optional[str]) -> Optional[str]:
    """Extracts and normalizes a DOI, stripping doi.org/dx.doi.org prefixes and trailing punctuation."""
    if not raw:
        return None
    s = raw.strip()
    s = re.sub(r"^https?://(?:dx\.)?doi\.org/", "", s, flags=re.IGNORECASE)
    s = re.sub(r"^doi:\s*", "", s, flags=re.IGNORECASE)
    m = DOI_REGEX.search(s)
    if not m:
        return None
    doi = m.group(1).rstrip(".,;:)]}>\"'")
    return doi if re.match(r"^10\.\d{4,9}/\S+$", doi) else None


def normalize_url(raw: Optional[str]) -> Optional[str]:
    """Strips trailing sentence punctuation from extracted URLs."""
    if not raw:
        return None
    u = raw.strip().rstrip(".,;:)]}>\"'")
    return u if u.startswith(("http://", "https://")) else None
SECTION_HEADING_REGEX = re.compile(
    r"^(?:\d+(?:\.\d+)*\s+[A-Z][A-Za-z0-9\s,\-]{2,60}|Abstract|Introduction|Background|Methods|Methodology|Results|Discussion|Conclusion|References|Bibliography|Works\s+Cited)\s*:?$",
    re.IGNORECASE,
)
BIB_START_REGEX = re.compile(
    r"^\s*(?:\d+(?:\.\d+)*\.?\s+)?(?:references|bibliography|works\s+cited|literature\s+cited)\s*:?\s*$",
    re.IGNORECASE,
)


class DocumentSegment(BaseModel):
    page_number: int = 1
    paragraph_index: int = 0
    text: str
    section_type: str = "body"  # body | table | footnote | bibliography | ocr | heading
    section_heading: Optional[str] = None
    extraction_method: str = "pdfplumber"  # pdfplumber | pypdf | rapidocr | tesseract | docx | text
    ocr_confidence: Optional[float] = None
    quality_score: float = 1.0
    is_ocr: bool = False


class StructuredDocument(BaseModel):
    doc_id: str = Field(default_factory=lambda: uuid.uuid4().hex[:12])
    doc_type: str
    page_count: int = 1
    full_text: str
    claim_extraction_text: Optional[str] = None
    segments: List[DocumentSegment] = Field(default_factory=list)
    dois: List[str] = Field(default_factory=list)
    urls: List[str] = Field(default_factory=list)
    layout_mode: str = "single-column"  # single-column | two-column | mixed | uncertain
    ocr_used: bool = False
    ocr_available: bool = True
    page_quality_scores: Dict[int, float] = Field(default_factory=dict)
    extraction_ms: int = 0
    ocr_ms: int = 0
    warnings: List[str] = Field(default_factory=list)


def _normalize_unicode_text(text: str) -> str:
    """NFKC-normalizes ligatures/compatibility chars while preserving math & special symbols."""
    return unicodedata.normalize("NFKC", text or "")


def _is_rapidocr_available() -> bool:
    try:
        import importlib.util
        return importlib.util.find_spec("rapidocr_onnxruntime") is not None and importlib.util.find_spec("pypdfium2") is not None
    except Exception:
        return False


def _is_tesseract_available() -> bool:
    """Returns True only if the native Tesseract OCR executable is present."""
    cmd = getattr(pytesseract.pytesseract, "tesseract_cmd", "tesseract") or "tesseract"
    return bool(shutil.which(cmd) or (os.path.isabs(cmd) and os.path.exists(cmd)))


def sanitize_upload_filename(filename: Optional[str] = None) -> str:
    """Sanitizes user upload filenames and prevents directory traversal."""
    if not filename:
        return f"{uuid.uuid4().hex}.dat"
    basename = os.path.basename(filename)
    clean_name = re.sub(r"[^a-zA-Z0-9_.-]", "_", basename)
    return f"{uuid.uuid4().hex[:12]}_{clean_name}"


class DocumentProcessor:
    """
    Service for secure validation, magic byte checking, ZIP-bomb protection,
    structured PDF/DOCX/TXT extraction, and OCR processing.
    """

    @staticmethod
    def validate_and_extract_document(
        filename: str,
        content: bytes,
    ) -> Tuple[str, str]:
        """Backward-compatible wrapper returning (extracted_text, document_type)."""
        structured = DocumentProcessor.extract_structured_document(filename, content)
        return structured.full_text, structured.doc_type

    @staticmethod
    def extract_structured_document(
        filename: str,
        content: bytes,
    ) -> StructuredDocument:
        """
        Validates document size, magic bytes, ZIP-bomb limits, and extracts
        page/paragraph-mapped text, DOIs, URLs, and OCR fallback where possible.
        """
        if not content or len(content) == 0:
            raise ValidationException("Uploaded file is empty.")

        if len(content) > MAX_DOCUMENT_SIZE_BYTES:
            raise ValidationException(
                f"File size exceeds maximum allowed limit of {MAX_DOCUMENT_SIZE_BYTES // (1024 * 1024)}MB."
            )

        lower_name = (filename or "").lower()

        if lower_name.endswith(".pdf") or content.startswith(b"%PDF-"):
            if not content.startswith(b"%PDF-"):
                raise ValidationException("File extension is .pdf but content is not a valid PDF document.")
            return DocumentProcessor._extract_pdf_structured(content)

        if lower_name.endswith(".docx") or (content.startswith(b"PK\x03\x04") and b"word/" in content[:2000]):
            if not content.startswith(b"PK\x03\x04"):
                raise ValidationException("File extension is .docx but content is not a valid OpenXML document.")
            return DocumentProcessor._extract_docx_structured(content)

        if lower_name.endswith(".txt") or lower_name.endswith(".text") or lower_name.endswith(".md"):
            text = DocumentProcessor._extract_txt(content)
            return DocumentProcessor._structure_plain_text(text, "text")

        if b"\x00" not in content[:1024]:
            try:
                text = DocumentProcessor._extract_txt(content)
                return DocumentProcessor._structure_plain_text(text, "text")
            except Exception:
                pass

        raise ValidationException(
            "Unsupported document format. Please upload a valid PDF, DOCX, or TXT file."
        )

    @staticmethod
    def _structure_plain_text(text: str, doc_type: str) -> StructuredDocument:
        paras = [p.strip() for p in re.split(r"\n\s*\n", text) if p.strip()]
        segments = [
            DocumentSegment(page_number=1, paragraph_index=idx + 1, text=p)
            for idx, p in enumerate(paras)
        ]
        dois = list(dict.fromkeys(DOI_REGEX.findall(text)))
        urls = list(dict.fromkeys(URL_REGEX.findall(text)))
        return StructuredDocument(
            doc_type=doc_type,
            page_count=1,
            full_text=text,
            segments=segments,
            dois=dois,
            urls=urls,
        )

    @staticmethod
    def _extract_pdf(content: bytes) -> str:
        return DocumentProcessor._extract_pdf_structured(content).full_text

    @staticmethod
    def _extract_pdf_page_layout(plumber_page) -> Tuple[str, List[str], str]:
        """
        Extracts text and tables from a pdfplumber page with two-column detection.
        Returns: (page_text, table_blocks, layout_label)
        """
        layout_label = "single-column"
        table_blocks: List[str] = []
        try:
            for tbl in plumber_page.extract_tables() or []:
                rows = [
                    " | ".join((cell or "").strip() for cell in row)
                    for row in tbl
                    if any((cell or "").strip() for cell in row)
                ]
                if rows:
                    table_blocks.append("[Table]\n" + "\n".join(rows))
        except Exception:
            pass

        words = plumber_page.extract_words(keep_blank_chars=False) or []
        width = float(getattr(plumber_page, "width", 0) or 0)
        height = float(getattr(plumber_page, "height", 0) or 0)

        if len(words) >= 12 and width > 0 and height > 0:
            # 1. Check 3-column layout first (gutters near width/3 and 2*width/3)
            g1 = width / 3.0
            g2 = (2.0 * width) / 3.0
            margin3 = max(4.0, width * 0.012)
            c1_words = [w for w in words if float(w["x1"]) <= g1 - margin3]
            c2_words = [
                w for w in words
                if float(w["x0"]) >= g1 + margin3 and float(w["x1"]) <= g2 - margin3
            ]
            c3_words = [w for w in words if float(w["x0"]) >= g2 + margin3]
            cross3 = [
                w for w in words
                if (float(w["x0"]) < g1 - margin3 and float(w["x1"]) > g1 + margin3)
                or (float(w["x0"]) < g2 - margin3 and float(w["x1"]) > g2 + margin3)
            ]
            if (
                len(words) >= 18
                and len(c1_words) >= len(words) * 0.15
                and len(c2_words) >= len(words) * 0.15
                and len(c3_words) >= len(words) * 0.15
                and len(cross3) <= len(words) * 0.15
            ):
                layout_label = "three-column"
                col_top = min(
                    min(float(w["top"]) for w in c1_words),
                    min(float(w["top"]) for w in c2_words),
                    min(float(w["top"]) for w in c3_words),
                )
                top_cross3 = [w for w in cross3 if float(w["bottom"]) <= col_top + 4.0]
                parts3: List[str] = []
                body_top3 = 0.0
                if top_cross3:
                    body_top3 = max(float(w["bottom"]) for w in top_cross3) + 1.0
                    top_txt = (
                        plumber_page.crop((0, 0, width, min(height, body_top3)))
                        .extract_text()
                        or ""
                    ).strip()
                    if top_txt:
                        parts3.append(top_txt)
                for cx0, cx1 in ((0, g1), (g1, g2), (g2, width)):
                    col_txt = (
                        plumber_page.crop((cx0, body_top3, cx1, height)).extract_text() or ""
                    ).strip()
                    if col_txt:
                        parts3.append(col_txt)
                combined3 = "\n\n".join(parts3).strip()
                if combined3:
                    return combined3, table_blocks, layout_label
                layout_label = "uncertain"

            # 2. Check 2-column layout (gutter near width/2)
            mid_x = width / 2.0
            margin = max(6.0, width * 0.015)
            left_words = [w for w in words if float(w["x1"]) <= mid_x - margin]
            right_words = [w for w in words if float(w["x0"]) >= mid_x + margin]
            cross_words = [
                w for w in words
                if float(w["x0"]) < mid_x - margin and float(w["x1"]) > mid_x + margin
            ]

            if (
                len(left_words) >= len(words) * 0.2
                and len(right_words) >= len(words) * 0.2
                and len(cross_words) <= len(words) * 0.15
            ):
                layout_label = "two-column"
                col_top = min(
                    min(float(w["top"]) for w in left_words),
                    min(float(w["top"]) for w in right_words),
                )
                top_cross = [w for w in cross_words if float(w["bottom"]) <= col_top + 4.0]
                parts: List[str] = []
                body_top = 0.0
                if top_cross:
                    body_top = max(float(w["bottom"]) for w in top_cross) + 1.0
                    top_txt = (
                        plumber_page.crop((0, 0, width, min(height, body_top)))
                        .extract_text()
                        or ""
                    ).strip()
                    if top_txt:
                        parts.append(top_txt)
                left_txt = (
                    plumber_page.crop((0, body_top, mid_x, height)).extract_text() or ""
                ).strip()
                right_txt = (
                    plumber_page.crop((mid_x, body_top, width, height)).extract_text() or ""
                ).strip()
                if left_txt:
                    parts.append(left_txt)
                if right_txt:
                    parts.append(right_txt)
                combined = "\n\n".join(parts).strip()
                if combined:
                    return combined, table_blocks, layout_label
                layout_label = "uncertain"

        plain_txt = (plumber_page.extract_text() or "").strip()
        return plain_txt, table_blocks, layout_label

    @staticmethod
    def _extract_pdf_structured(content: bytes) -> StructuredDocument:
        try:
            reader = pypdf.PdfReader(io.BytesIO(content))
            if reader.is_encrypted:
                raise ValidationException(
                    "PDF is password protected or encrypted. Please upload an unencrypted document."
                )

            num_pages = len(reader.pages)
            if num_pages == 0:
                raise ValidationException("PDF contains zero pages.")
            if num_pages > MAX_PDF_PAGES:
                raise ValidationException(
                    f"PDF exceeds maximum supported page limit of {MAX_PDF_PAGES} pages."
                )

            raw_page_texts: List[str] = []
            page_tables: List[List[str]] = []
            page_layouts: List[str] = []
            urls: List[str] = []
            warnings: List[str] = []

            plumber_pages = None
            plumber_doc = None
            try:
                plumber_doc = pdfplumber.open(io.BytesIO(content))
                plumber_pages = plumber_doc.pages
            except Exception as pl_err:
                warnings.append(f"Layout-aware PDF parser fallback to pypdf: {pl_err}")

            try:
                for idx, page in enumerate(reader.pages):
                    page_text = ""
                    tbls: List[str] = []
                    layout = "single-column"
                    if plumber_pages is not None and idx < len(plumber_pages):
                        try:
                            page_text, tbls, layout = DocumentProcessor._extract_pdf_page_layout(
                                plumber_pages[idx]
                            )
                        except Exception as p_err:
                            layout = "uncertain"
                            warnings.append(f"Page {idx + 1} layout parse fallback: {p_err}")
                    if not page_text:
                        page_text = (page.extract_text() or "").strip()
                    raw_page_texts.append(page_text)
                    page_tables.append(tbls)
                    page_layouts.append(layout)

                    # Extract PDF link annotations (/Annots -> /A -> /URI)
                    try:
                        annots = page.get("/Annots") or []
                        for annot in annots:
                            obj = annot.get_object()
                            action = obj.get("/A")
                            if action and "/URI" in action:
                                uri = str(action["/URI"]).strip()
                                if uri.startswith(("http://", "https://")) and uri not in urls:
                                    urls.append(uri)
                    except Exception:
                        pass
            finally:
                if plumber_doc is not None:
                    try:
                        plumber_doc.close()
                    except Exception:
                        pass

            # Detect & strip repeated running headers/footers across >=3 pages
            edge_line_counts: Counter = Counter()
            if num_pages >= 3:
                for pt in raw_page_texts:
                    lines = [ln.strip() for ln in pt.splitlines() if ln.strip()]
                    if lines:
                        edge_line_counts[lines[0]] += 1
                        if len(lines) > 1:
                            edge_line_counts[lines[-1]] += 1
            repeated_edges = {
                ln for ln, cnt in edge_line_counts.items()
                if num_pages >= 3 and cnt >= max(3, num_pages // 2) and len(ln) <= 120
            }

            t_start = time.perf_counter()
            t_ocr_total_ms = 0
            segments: List[DocumentSegment] = []
            page_blocks: List[str] = []
            claim_blocks: List[str] = []
            page_quality_scores: Dict[int, float] = {}
            ocr_used = False
            rapid_avail = _is_rapidocr_available()
            tess_avail = _is_tesseract_available()
            ocr_avail = rapid_avail or tess_avail
            para_counter = 0
            in_bibliography = False
            current_heading: Optional[str] = None

            for page_idx, pt in enumerate(raw_page_texts, start=1):
                norm_pt = _normalize_unicode_text(pt)
                cleaned_lines = [
                    ln for ln in norm_pt.splitlines()
                    if ln.strip() and ln.strip() not in repeated_edges
                ]
                cleaned_page = "\n".join(cleaned_lines).strip()
                is_page_ocr = False
                page_ocr_conf: Optional[float] = None
                method_used = "pdfplumber" if plumber_pages is not None else "pypdf"

                # Scanned / image-only / insufficient-text page OCR fallback via pypdfium2 + RapidOCR
                if len(cleaned_page) < MIN_SELECTABLE_CHARS_PER_PAGE:
                    if rapid_avail:
                        t_ocr0 = time.perf_counter()
                        try:
                            from PIL import Image
                            from backend.app.services.screenshot_ocr_service import ScreenshotOcrService

                            pil_imgs = []
                            try:
                                import pypdfium2 as pdfium

                                pdf_doc = pdfium.PdfDocument(io.BytesIO(content))
                                try:
                                    fpage = pdf_doc[page_idx - 1]
                                    pil_imgs.append(fpage.render(scale=2.0).to_pil().convert("RGB"))
                                finally:
                                    pdf_doc.close()
                            except Exception:
                                for emb_img in getattr(reader.pages[page_idx - 1], "images", []) or []:
                                    try:
                                        pil_imgs.append(
                                            Image.open(io.BytesIO(emb_img.data)).convert("RGB")
                                        )
                                    except Exception:
                                        pass

                            blocks = []
                            for pil_img in pil_imgs:
                                img_blocks = ScreenshotOcrService._run_rapidocr(pil_img)
                                if not img_blocks:
                                    for angle in (90, 270, 180):
                                        rot_img = pil_img.rotate(angle, expand=True)
                                        rot_blocks = ScreenshotOcrService._run_rapidocr(rot_img)
                                        if rot_blocks:
                                            img_blocks = rot_blocks
                                            warnings.append(
                                                f"Page {page_idx} OCR detected text after {angle}-degree rotation."
                                            )
                                            break
                                blocks.extend(img_blocks)
                            ocr_txt = ScreenshotOcrService._reconstruct_text(blocks)
                            if ocr_txt:
                                page_ocr_conf = round(
                                    sum(b["confidence"] for b in blocks) / len(blocks), 4
                                )
                                ocr_used = True
                                is_page_ocr = True
                                method_used = "rapidocr"
                                cleaned_page = _normalize_unicode_text(ocr_txt).strip()
                                warnings.append(
                                    f"Page {page_idx} had insufficient selectable text; extracted via RapidOCR (confidence: {page_ocr_conf * 100:.0f}%, verify accuracy)."
                                )
                        except Exception as rapid_err:
                            warnings.append(
                                f"Page {page_idx} RapidOCR extraction failed: {rapid_err}"
                            )
                        finally:
                            t_ocr_total_ms += int((time.perf_counter() - t_ocr0) * 1000)

                    elif tess_avail:
                        try:
                            ocr_chunks: List[str] = []
                            for img_idx, img_file in enumerate(reader.pages[page_idx - 1].images, start=1):
                                img = Image.open(io.BytesIO(img_file.data))
                                ocr_txt = pytesseract.image_to_string(img).strip()
                                if ocr_txt:
                                    ocr_chunks.append(ocr_txt)
                            if ocr_chunks:
                                ocr_used = True
                                is_page_ocr = True
                                method_used = "tesseract"
                                cleaned_page = _normalize_unicode_text("\n".join(ocr_chunks)).strip()
                                warnings.append(
                                    f"Page {page_idx} had no selectable text; extracted via Tesseract OCR (verify accuracy)."
                                )
                        except Exception as tess_err:
                            warnings.append(f"Page {page_idx} Tesseract OCR failed: {tess_err}")
                    else:
                        warnings.append(
                            f"Page {page_idx} has insufficient selectable text and no OCR engine is available."
                        )

                if not cleaned_page:
                    page_quality_scores[page_idx] = 0.0
                    warnings.append(f"Page {page_idx} yielded no readable text.")
                    continue

                page_q = (
                    round(min(1.0, page_ocr_conf or 0.75), 3)
                    if is_page_ocr
                    else (0.95 if len(cleaned_page) >= 80 else 0.65)
                )
                page_quality_scores[page_idx] = page_q
                page_blocks.append(cleaned_page)

                paras = [p.strip() for p in re.split(r"\n\s*\n", cleaned_page) if p.strip()]
                if not paras:
                    paras = [cleaned_page]
                for p in paras:
                    first_ln = p.splitlines()[0].strip() if p.splitlines() else ""
                    if BIB_START_REGEX.match(first_ln):
                        in_bibliography = True
                    elif SECTION_HEADING_REGEX.match(p):
                        current_heading = p
                        if not BIB_START_REGEX.match(p):
                            in_bibliography = False

                    sec_type = (
                        "bibliography"
                        if in_bibliography
                        else ("ocr" if is_page_ocr else ("heading" if SECTION_HEADING_REGEX.match(p) else "body"))
                    )
                    para_counter += 1
                    segments.append(
                        DocumentSegment(
                            page_number=page_idx,
                            paragraph_index=para_counter,
                            text=p,
                            section_type=sec_type,
                            section_heading=current_heading,
                            extraction_method=method_used,
                            ocr_confidence=page_ocr_conf,
                            quality_score=page_q,
                            is_ocr=is_page_ocr,
                        )
                    )
                    if sec_type not in ("bibliography", "heading"):
                        claim_blocks.append(p)

                for tbl_txt in page_tables[page_idx - 1]:
                    norm_tbl = _normalize_unicode_text(tbl_txt)
                    if norm_tbl not in cleaned_page:
                        para_counter += 1
                        page_blocks.append(norm_tbl)
                        claim_blocks.append(norm_tbl)
                        segments.append(
                            DocumentSegment(
                                page_number=page_idx,
                                paragraph_index=para_counter,
                                text=norm_tbl,
                                section_type="table",
                                section_heading=current_heading,
                                extraction_method=method_used,
                                quality_score=page_q,
                            )
                        )

            full_text = "\n\n".join(page_blocks).strip()
            if not full_text:
                detail = f" ({'; '.join(warnings)})" if warnings else ""
                raise ValidationException(
                    f"No selectable text found in PDF{detail}."
                )

            claim_extraction_text = "\n\n".join(claim_blocks).strip() or full_text
            dois = list(dict.fromkeys(DOI_REGEX.findall(full_text)))
            for u in URL_REGEX.findall(full_text):
                if u not in urls:
                    urls.append(u)

            distinct_layouts = set(page_layouts)
            if "uncertain" in distinct_layouts:
                overall_layout = "uncertain"
            elif distinct_layouts == {"three-column"}:
                overall_layout = "three-column"
            elif distinct_layouts == {"two-column"}:
                overall_layout = "two-column"
            elif len(distinct_layouts) > 1:
                overall_layout = "mixed"
            else:
                overall_layout = "single-column"

            total_ms = int((time.perf_counter() - t_start) * 1000)
            return StructuredDocument(
                doc_type="document",
                page_count=num_pages,
                full_text=full_text,
                claim_extraction_text=claim_extraction_text,
                segments=segments,
                dois=dois,
                urls=urls,
                layout_mode=overall_layout,
                ocr_used=ocr_used,
                ocr_available=ocr_avail,
                page_quality_scores=page_quality_scores,
                extraction_ms=total_ms,
                ocr_ms=t_ocr_total_ms,
                warnings=warnings,
            )
        except ValidationException:
            raise
        except Exception as e:
            logger.error(f"Error extracting PDF: {e}")
            raise ValidationException(f"Corrupt or unreadable PDF document: {e}")

    @staticmethod
    def _extract_docx(content: bytes) -> str:
        return DocumentProcessor._extract_docx_structured(content).full_text

    @staticmethod
    def _extract_docx_structured(content: bytes) -> StructuredDocument:
        try:
            with zipfile.ZipFile(io.BytesIO(content)) as zf:
                infos = zf.infolist()
                if len(infos) > MAX_DOCX_ZIP_ENTRIES:
                    raise ValidationException("DOCX archive exceeds maximum allowed entry count.")
                total_uncompressed = sum(info.file_size for info in infos)
                if total_uncompressed > MAX_DOCX_UNCOMPRESSED_BYTES:
                    raise ValidationException(
                        "DOCX uncompressed content exceeds safety limit (possible ZIP bomb)."
                    )
                names = set(zf.namelist())
                if "word/document.xml" not in names:
                    raise ValidationException("Invalid DOCX format: missing word/document.xml")

                # Extract hyperlinks from relationships
                urls: List[str] = []
                if "word/_rels/document.xml.rels" in names:
                    try:
                        rels_xml = ET.fromstring(zf.read("word/_rels/document.xml.rels"))
                        for rel in rels_xml:
                            target = rel.attrib.get("Target", "")
                            if target.startswith(("http://", "https://")) and target not in urls:
                                urls.append(target)
                    except Exception:
                        pass

                # Extract footnotes/endnotes text
                extra_notes: List[Tuple[str, str]] = []
                for note_path, note_label in (
                    ("word/footnotes.xml", "footnote"),
                    ("word/endnotes.xml", "footnote"),
                ):
                    if note_path in names:
                        try:
                            root = ET.fromstring(zf.read(note_path))
                            for elem in root.iter():
                                if elem.tag.endswith("}p"):
                                    txt = "".join(t.text or "" for t in elem.iter() if t.tag.endswith("}t")).strip()
                                    if txt:
                                        extra_notes.append((note_label, txt))
                        except Exception:
                            pass

            t_start = time.perf_counter()
            doc = docx.Document(io.BytesIO(content))
            segments: List[DocumentSegment] = []
            paragraphs: List[str] = []
            claim_blocks: List[str] = []
            para_idx = 0
            in_bibliography = False
            current_heading: Optional[str] = None

            for p in doc.paragraphs:
                txt = _normalize_unicode_text(p.text).strip()
                if txt:
                    first_ln = txt.splitlines()[0].strip() if txt.splitlines() else ""
                    if BIB_START_REGEX.match(first_ln):
                        in_bibliography = True
                    elif SECTION_HEADING_REGEX.match(txt):
                        current_heading = txt
                        if not BIB_START_REGEX.match(txt):
                            in_bibliography = False
                    sec_type = (
                        "bibliography"
                        if in_bibliography
                        else ("heading" if SECTION_HEADING_REGEX.match(txt) else "body")
                    )
                    para_idx += 1
                    paragraphs.append(txt)
                    segments.append(
                        DocumentSegment(
                            page_number=1,
                            paragraph_index=para_idx,
                            text=txt,
                            section_type=sec_type,
                            section_heading=current_heading,
                            extraction_method="python-docx",
                        )
                    )
                    if sec_type not in ("bibliography", "heading"):
                        claim_blocks.append(txt)

            for table in doc.tables:
                for row in table.rows:
                    row_text = _normalize_unicode_text(
                        " | ".join(cell.text.strip() for cell in row.cells if cell.text.strip())
                    ).strip()
                    if row_text:
                        para_idx += 1
                        paragraphs.append(row_text)
                        claim_blocks.append(row_text)
                        segments.append(
                            DocumentSegment(
                                page_number=1,
                                paragraph_index=para_idx,
                                text=row_text,
                                section_type="table",
                                section_heading=current_heading,
                                extraction_method="python-docx",
                            )
                        )

            for note_type, note_txt in extra_notes:
                norm_note = _normalize_unicode_text(note_txt).strip()
                if not norm_note:
                    continue
                para_idx += 1
                paragraphs.append(norm_note)
                claim_blocks.append(norm_note)
                segments.append(
                    DocumentSegment(
                        page_number=1,
                        paragraph_index=para_idx,
                        text=norm_note,
                        section_type=note_type,
                        section_heading=current_heading,
                        extraction_method="python-docx",
                    )
                )

            full_text = "\n\n".join(paragraphs).strip()
            if not full_text:
                raise ValidationException("DOCX file contains no readable text.")

            claim_extraction_text = "\n\n".join(claim_blocks).strip() or full_text
            dois = list(dict.fromkeys(DOI_REGEX.findall(full_text)))
            for u in URL_REGEX.findall(full_text):
                if u not in urls:
                    urls.append(u)

            total_ms = int((time.perf_counter() - t_start) * 1000)
            return StructuredDocument(
                doc_type="document",
                page_count=1,
                full_text=full_text,
                claim_extraction_text=claim_extraction_text,
                segments=segments,
                dois=dois,
                urls=urls,
                page_quality_scores={1: 0.95},
                extraction_ms=total_ms,
            )
        except ValidationException:
            raise
        except Exception as e:
            logger.error(f"Error extracting DOCX: {e}")
            raise ValidationException(f"Corrupt or invalid DOCX document: {e}")

    @staticmethod
    def _extract_txt(content: bytes) -> str:
        if b"\x00" in content:
            raise ValidationException("Binary or executable content detected in text file.")

        try:
            text = content.decode("utf-8")
        except UnicodeDecodeError:
            try:
                text = content.decode("latin-1")
            except Exception as e:
                raise ValidationException(f"Could not decode text file: {e}")

        clean_text = text.strip()
        if not clean_text:
            raise ValidationException("Text file is empty.")
        return clean_text

    @staticmethod
    def validate_and_ocr_image(
        filename: str,
        content: bytes,
    ) -> Dict[str, Any]:
        """
        Validates image magic bytes and performs Optical Character Recognition (OCR)
        using ScreenshotOcrService (RapidOCR ONNX).
        """
        from backend.app.services.screenshot_ocr_service import ScreenshotOcrService

        return ScreenshotOcrService.process_screenshot(filename, content)
