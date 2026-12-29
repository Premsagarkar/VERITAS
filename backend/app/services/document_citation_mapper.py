import asyncio
import re
from typing import Any, Dict, List, Optional

from backend.app.core.logging import logger
from backend.app.schemas.citation import CitationVerdictEnum
from backend.app.services.citation_service import CitationService
from backend.app.services.document_processor import (
    DOI_REGEX,
    URL_REGEX,
    DocumentSegment,
    StructuredDocument,
    normalize_doi,
    normalize_url,
)
from pydantic import BaseModel, Field

REF_HEADER_REGEX = re.compile(
    r"^\s*(?:\d+(?:\.\d+)*\.?\s+)?(?:references|bibliography|works\s+cited|literature\s+cited|citations)\s*:?\s*$",
    re.IGNORECASE,
)
NUMBERED_REF_REGEX = re.compile(r"^\s*(?:\[(\d+)\]|(\d+)[\.\)])\s+(.+)$")
INLINE_NUM_CITE_REGEX = re.compile(r"\[(\d+(?:\s*[-,–]\s*\d+)*)\]")
AUTHOR_YEAR_REGEX = re.compile(
    r"\(([A-Z][A-Za-z\-]+(?:\s+(?:&|and)\s+[A-Z][A-Za-z\-]+|\s+et\s+al\.)?),?\s*((?:19|20)\d{2}[a-z]?)\)"
)


RFC_REF_REGEX = re.compile(r"\bRFC\s*[-#:]?\s*(\d{3,5})\b", re.IGNORECASE)
ARXIV_REF_REGEX = re.compile(r"\barXiv:\s*(\d{4}\.\d{4,5}(?:v\d+)?)\b", re.IGNORECASE)
PMID_REF_REGEX = re.compile(r"\bPMID:\s*(\d{5,10})\b", re.IGNORECASE)
ISBN_REF_REGEX = re.compile(r"\bISBN(?:-1[03])?:?\s*([0-9X\-]{10,17})\b", re.IGNORECASE)
ISSN_REF_REGEX = re.compile(r"\bISSN:?\s*(\d{4}-\d{3}[\dX])\b", re.IGNORECASE)


class BibliographyEntry(BaseModel):
    ref_id: str
    raw_text: str
    doi: Optional[str] = None
    url: Optional[str] = None
    identifier_type: str = "text"  # doi | url | rfc | arxiv | pmid | isbn | issn | text
    identifier_value: Optional[str] = None


class ClaimCitationMapping(BaseModel):
    claim_id: str
    page_number: int = 1
    paragraph_index: int = 0
    citation_markers: List[str] = Field(default_factory=list)
    matched_refs: List[BibliographyEntry] = Field(default_factory=list)
    citation_status: str = "UNCITED"  # DIRECT_SUPPORT | PARTIAL_SUPPORT | CONTRADICTION | NO_DIRECT_SUPPORT | MISMATCHED_CITATION | MISSING_REFERENCE | SOURCE_UNAVAILABLE | REQUIRES_REVIEW | UNCITED
    source_availability: str = "NOT_APPLICABLE"  # VALID_ACCESSIBLE | VALID_INACCESSIBLE | INVALID_DOI_OR_URL | PAYWALLED | RETRIEVAL_FAILED | METADATA_MISMATCH | NOT_APPLICABLE
    citation_source_url: Optional[str] = None
    citation_title: Optional[str] = None
    citation_explanation: Optional[str] = None


class DocumentCitationMapper:
    """
    Extracts bibliography entries, maps claims to page/paragraph locations and
    inline citation markers, and verifies cited DOIs/URLs via CitationService.
    """

    def __init__(self, citation_service: Optional[CitationService] = None):
        self.citation_service = citation_service

    @staticmethod
    def _finalize_bib_entry(ref_id: str, lines_buf: List[str]) -> BibliographyEntry:
        # Join wrapped lines cleanly (avoid inserting spaces inside broken URLs or DOIs)
        joined = ""
        for part in lines_buf:
            p = part.strip()
            if not joined:
                joined = p
            else:
                last_tok = joined.split()[-1] if joined.split() else ""
                is_url_or_doi_wrap = (
                    joined.endswith(("/", "-"))
                    or bool(re.search(r"(?:^|[\s(])(?:htt|http|https|https?:/|doi:10\.|10\.\d{4,9}/)\S*$", last_tok, re.IGNORECASE))
                    or bool(re.match(r"^(?:ps?://|://|[a-z0-9\-._~:/?#\[\]@!$&'()*+,;=%]+(?:[/?#=&]|$))", p) and ("http://" in last_tok.lower() or "https://" in last_tok.lower() or last_tok.lower().endswith(("htt", "http", "https", "https:", "https:/"))))
                )
                if is_url_or_doi_wrap and " " not in p:
                    joined += p
                else:
                    joined += " " + p
        doi_m = DOI_REGEX.search(joined)
        url_m = URL_REGEX.search(joined)
        norm_doi = normalize_doi(doi_m.group(1) if doi_m else None)
        norm_url = normalize_url(url_m.group(0) if url_m else None)
        if not norm_doi and norm_url and "doi.org/" in norm_url.lower():
            norm_doi = normalize_doi(norm_url)

        id_type = "text"
        id_val: Optional[str] = None
        if norm_doi:
            id_type = "doi"
            id_val = norm_doi
        elif norm_url:
            id_type = "url"
            id_val = norm_url
        else:
            rfc_m = RFC_REF_REGEX.search(joined)
            arxiv_m = ARXIV_REF_REGEX.search(joined)
            pmid_m = PMID_REF_REGEX.search(joined)
            isbn_m = ISBN_REF_REGEX.search(joined)
            issn_m = ISSN_REF_REGEX.search(joined)
            if rfc_m:
                id_type = "rfc"
                id_val = f"RFC {rfc_m.group(1)}"
                norm_url = f"https://www.rfc-editor.org/rfc/rfc{rfc_m.group(1)}"
            elif arxiv_m:
                id_type = "arxiv"
                id_val = f"arXiv:{arxiv_m.group(1)}"
                norm_url = f"https://arxiv.org/abs/{arxiv_m.group(1)}"
            elif pmid_m:
                id_type = "pmid"
                id_val = f"PMID:{pmid_m.group(1)}"
                norm_url = f"https://pubmed.ncbi.nlm.nih.gov/{pmid_m.group(1)}/"
            elif isbn_m:
                id_type = "isbn"
                id_val = isbn_m.group(1)
            elif issn_m:
                id_type = "issn"
                id_val = issn_m.group(1)

        return BibliographyEntry(
            ref_id=ref_id,
            raw_text=joined,
            doi=norm_doi,
            url=norm_url,
            identifier_type=id_type,
            identifier_value=id_val,
        )

    @staticmethod
    def parse_bibliography(doc: StructuredDocument) -> List[BibliographyEntry]:
        entries: List[BibliographyEntry] = []
        in_refs = False
        seen_ids = set()
        cur_ref_id: Optional[str] = None
        cur_lines: List[str] = []

        def _flush():
            nonlocal cur_ref_id, cur_lines
            if cur_ref_id is not None and cur_lines:
                entries.append(DocumentCitationMapper._finalize_bib_entry(cur_ref_id, cur_lines))
            cur_ref_id = None
            cur_lines = []

        for seg in doc.segments:
            if seg.section_type == "bibliography":
                in_refs = True
            lines = [ln.strip() for ln in seg.text.splitlines() if ln.strip()]
            for ln in lines:
                if len(ln) <= 65 and REF_HEADER_REGEX.match(ln):
                    _flush()
                    in_refs = True
                    continue

                m = NUMBERED_REF_REGEX.match(ln)
                if m and (in_refs or DOI_REGEX.search(ln) or URL_REGEX.search(ln)):
                    _flush()
                    ref_id = m.group(1) or m.group(2)
                    body = m.group(3).strip()
                    if ref_id not in seen_ids:
                        seen_ids.add(ref_id)
                        cur_ref_id = ref_id
                        cur_lines = [body]
                elif cur_ref_id is not None:
                    # Stop absorbing if we hit a table block or document end marker
                    if ln.startswith("[Table]") or re.match(r"^(?:End of document|End of test fixture)\b", ln, re.IGNORECASE):
                        _flush()
                        continue
                    # Continuation line of the current wrapped bibliography entry
                    cur_lines.append(ln)
                elif in_refs:
                    # Unnumbered reference line inside References section (e.g. APA author-year entry)
                    if DOI_REGEX.search(ln) or URL_REGEX.search(ln) or re.match(r"^[A-Z][A-Za-z\-]+,", ln):
                        _flush()
                        ref_id = f"R{len(entries) + 1}"
                        cur_ref_id = ref_id
                        cur_lines = [ln]

        _flush()

        # Fallback: include normalized standalone DOIs/URLs found in document if no bibliography parsed
        if not entries:
            for idx, raw_doi in enumerate(doc.dois, start=1):
                nd = normalize_doi(raw_doi)
                if nd:
                    entries.append(BibliographyEntry(ref_id=f"DOI-{idx}", raw_text=nd, doi=nd))
            for idx, raw_url in enumerate(doc.urls, start=1):
                nu = normalize_url(raw_url)
                if nu:
                    entries.append(BibliographyEntry(ref_id=f"URL-{idx}", raw_text=nu, url=nu))

        return entries

    @staticmethod
    def locate_segment_for_claim(claim_text: str, segments: List[DocumentSegment]) -> DocumentSegment:
        if not segments:
            return DocumentSegment(page_number=1, paragraph_index=0, text=claim_text)
        needle = " ".join(claim_text.lower().split())[:60]
        for seg in segments:
            hay = " ".join(seg.text.lower().split())
            if needle and needle in hay:
                return seg
        # Word-overlap fallback
        claim_words = set(re.findall(r"\b\w{4,}\b", claim_text.lower()))
        if claim_words:
            best_seg = segments[0]
            best_overlap = 0
            for seg in segments:
                seg_words = set(re.findall(r"\b\w{4,}\b", seg.text.lower()))
                overlap = len(claim_words.intersection(seg_words))
                if overlap > best_overlap:
                    best_overlap = overlap
                    best_seg = seg
            return best_seg
        return segments[0]

    @staticmethod
    def _expand_num_group(grp: str) -> List[str]:
        nums: List[str] = []
        for token in grp.split(","):
            t = token.strip().replace("–", "-").replace("—", "-")
            if "-" in t:
                parts = [p.strip() for p in t.split("-", 1)]
                if len(parts) == 2 and parts[0].isdigit() and parts[1].isdigit():
                    a, b = int(parts[0]), int(parts[1])
                    if 0 <= b - a <= 20:
                        nums.extend(str(x) for x in range(a, b + 1))
                        continue
            if t.isdigit():
                nums.append(t)
        return nums

    @staticmethod
    def find_markers_for_claim(
        claim_text: str,
        segment_text: str,
        bib_entries: List[BibliographyEntry],
    ) -> tuple[List[str], List[BibliographyEntry]]:
        by_id = {e.ref_id: e for e in bib_entries}
        markers: List[str] = []
        matched: List[BibliographyEntry] = []
        seen_ref_ids = set()

        search_scope = f"{claim_text} {segment_text}"
        for grp in INLINE_NUM_CITE_REGEX.findall(search_scope):
            for num in DocumentCitationMapper._expand_num_group(grp):
                markers.append(f"[{num}]")
                if num in by_id and num not in seen_ref_ids:
                    seen_ref_ids.add(num)
                    matched.append(by_id[num])

        for author, year in AUTHOR_YEAR_REGEX.findall(search_scope):
            marker = f"({author}, {year})"
            markers.append(marker)
            surname = author.lower().split()[0]
            for e in bib_entries:
                if e.ref_id not in seen_ref_ids and surname in e.raw_text.lower() and year in e.raw_text:
                    seen_ref_ids.add(e.ref_id)
                    matched.append(e)

        for raw_doi in DOI_REGEX.findall(search_scope):
            doi = normalize_doi(raw_doi)
            if not doi:
                continue
            markers.append(doi)
            existing = next((e for e in bib_entries if e.doi == doi), None)
            if existing and existing.ref_id not in seen_ref_ids:
                seen_ref_ids.add(existing.ref_id)
                matched.append(existing)
            elif not existing:
                matched.append(BibliographyEntry(ref_id=doi, raw_text=doi, doi=doi))

        for raw_url in URL_REGEX.findall(search_scope):
            url = normalize_url(raw_url)
            if not url:
                continue
            markers.append(url)
            existing = next((e for e in bib_entries if e.url == url), None)
            if existing and existing.ref_id not in seen_ref_ids:
                seen_ref_ids.add(existing.ref_id)
                matched.append(existing)

        for rfc_num in RFC_REF_REGEX.findall(search_scope):
            marker = f"RFC {rfc_num}"
            markers.append(marker)
            rfc_url = f"https://www.rfc-editor.org/rfc/rfc{rfc_num}"
            existing = next(
                (e for e in bib_entries if e.identifier_value == marker or e.url == rfc_url),
                None,
            )
            if existing and existing.ref_id not in seen_ref_ids:
                seen_ref_ids.add(existing.ref_id)
                matched.append(existing)
            elif not existing and marker not in seen_ref_ids:
                seen_ref_ids.add(marker)
                matched.append(
                    BibliographyEntry(
                        ref_id=marker,
                        raw_text=marker,
                        url=rfc_url,
                        identifier_type="rfc",
                        identifier_value=marker,
                    )
                )

        for arxiv_id in ARXIV_REF_REGEX.findall(search_scope):
            marker = f"arXiv:{arxiv_id}"
            markers.append(marker)
            ax_url = f"https://arxiv.org/abs/{arxiv_id}"
            existing = next((e for e in bib_entries if e.identifier_value == marker or e.url == ax_url), None)
            if existing and existing.ref_id not in seen_ref_ids:
                seen_ref_ids.add(existing.ref_id)
                matched.append(existing)
            elif not existing and marker not in seen_ref_ids:
                seen_ref_ids.add(marker)
                matched.append(
                    BibliographyEntry(
                        ref_id=marker,
                        raw_text=marker,
                        url=ax_url,
                        identifier_type="arxiv",
                        identifier_value=marker,
                    )
                )
            elif not existing:
                matched.append(BibliographyEntry(ref_id=url, raw_text=url, url=url))

        return list(dict.fromkeys(markers)), matched

    async def map_and_verify_claims(
        self,
        doc: StructuredDocument,
        claims: List[Any],
        verify_online: bool = True,
        max_citations_to_verify: int = 8,
    ) -> Dict[str, Any]:
        """
        Maps claims to pages, paragraphs, and bibliography entries, and optionally
        verifies cited DOIs/URLs against real scholarly/web sources.
        """
        bib_entries = self.parse_bibliography(doc)
        mappings: Dict[str, ClaimCitationMapping] = {}
        verify_tasks = []
        task_keys: List[tuple[str, BibliographyEntry]] = []

        for claim in claims:
            c_id = getattr(claim, "id", "")
            orig_text = getattr(claim, "original_claim", "") or ""
            c_text = getattr(claim, "rewritten_claim", None) or orig_text
            seg = self.locate_segment_for_claim(c_text, doc.segments)
            markers, matched = self.find_markers_for_claim(orig_text, "", bib_entries)
            if not markers:
                # Try matching the closest sentence within seg.text first so multi-claim paragraphs keep per-sentence markers
                # Collapse single line breaks inside wrapped PDF paragraphs before sentence splitting
                unwrapped_seg = re.sub(r"(?<!\n)\n(?!\n)", " ", seg.text)
                sentences = [s.strip() for s in re.split(r"(?<=[.!?])\s+", unwrapped_seg) if s.strip()]
                claim_words = set(re.findall(r"\b\w{4,}\b", c_text.lower()))
                best_sent = ""
                best_ov = 0
                for sent in sentences:
                    ov = len(claim_words.intersection(re.findall(r"\b\w{4,}\b", sent.lower())))
                    if ov > best_ov:
                        best_ov = ov
                        best_sent = sent
                if best_sent:
                    markers, matched = self.find_markers_for_claim(c_text, best_sent, bib_entries)
            else:
                best_ov = 0
            if not markers and best_ov < 2:
                markers, matched = self.find_markers_for_claim(c_text, seg.text, bib_entries)
            if not markers and doc.segments:
                # Check adjacent segment in case citation appears at end of next paragraph
                try:
                    s_idx = doc.segments.index(seg)
                    if s_idx + 1 < len(doc.segments):
                        next_seg = doc.segments[s_idx + 1]
                        next_first = next_seg.text.splitlines()[0].strip() if next_seg.text.splitlines() else ""
                        if (
                            next_seg.section_type != "bibliography"
                            and next_seg.page_number == seg.page_number
                            and not REF_HEADER_REGEX.match(next_first)
                            and not NUMBERED_REF_REGEX.match(next_first)
                        ):
                            markers, matched = self.find_markers_for_claim(
                                c_text, next_seg.text, bib_entries
                            )
                except ValueError:
                    pass

            if matched:
                has_resolvable = any(r.doi or r.url for r in matched)
                init_status = "NO_DIRECT_SUPPORT" if has_resolvable else "REQUIRES_REVIEW"
            elif markers:
                init_status = "MISSING_REFERENCE"
            else:
                init_status = "UNCITED"

            mapping = ClaimCitationMapping(
                claim_id=c_id,
                page_number=seg.page_number,
                paragraph_index=seg.paragraph_index,
                citation_markers=markers,
                matched_refs=matched,
                citation_status=init_status,
            )
            mappings[c_id] = mapping

            if verify_online and self.citation_service and matched and len(verify_tasks) < max_citations_to_verify:
                primary_ref = next((r for r in matched if r.doi or r.url), None)
                if primary_ref:
                    target = primary_ref.doi or primary_ref.url
                    task_keys.append((c_id, primary_ref))
                    verify_tasks.append(
                        self.citation_service.verify_citation(claim=c_text, citation=target)
                    )

        ref_outcomes: Dict[str, str] = {}  # ref_id -> DIRECT_SUPPORT | PARTIAL_SUPPORT | CONTRADICTS_CLAIM | NO_DIRECT_SUPPORT | MISMATCHED_CITATION | INVALID_DOI_OR_URL | SOURCE_UNAVAILABLE | REQUIRES_REVIEW
        ref_resolved: set[str] = set()

        if verify_tasks:
            results = await asyncio.gather(*verify_tasks, return_exceptions=True)
            for (c_id, ref), res in zip(task_keys, results):
                m = mappings[c_id]
                if isinstance(res, Exception):
                    logger.warning(f"Document citation check failed for {c_id}: {res}")
                    m.citation_status = "SOURCE_UNAVAILABLE"
                    ref_outcomes.setdefault(ref.ref_id, "SOURCE_UNAVAILABLE")
                    continue

                m.citation_source_url = res.resolvedSourceUrl or ref.url or (f"https://doi.org/{ref.doi}" if ref.doi else None)
                m.citation_title = res.sourceTitle
                m.citation_explanation = res.explanation

                # Map 3rd dimension: source_availability
                acc = getattr(res, "accessStatus", "OPEN")
                if getattr(res, "metadataMismatch", False):
                    m.source_availability = "METADATA_MISMATCH"
                elif acc == "PAYWALLED":
                    m.source_availability = "PAYWALLED"
                    ref_resolved.add(ref.ref_id)
                elif acc == "JS_REQUIRED":
                    m.source_availability = "VALID_INACCESSIBLE"
                    ref_resolved.add(ref.ref_id)
                elif acc == "UNAVAILABLE":
                    # Only label INVALID_DOI_OR_URL when the identifier/URL itself is demonstrably invalid
                    expl_low = (res.explanation or "").lower()
                    if any(k in expl_low for k in ("invalid", "malformed", "not found", "404", "does not exist", "nonexistent")):
                        m.source_availability = "INVALID_DOI_OR_URL"
                    else:
                        m.source_availability = "RETRIEVAL_FAILED"
                else:
                    m.source_availability = "VALID_ACCESSIBLE"
                    ref_resolved.add(ref.ref_id)

                if getattr(res, "metadataMismatch", False):
                    m.citation_status = "MISMATCHED_CITATION"
                    ref_outcomes[ref.ref_id] = "MISMATCHED_CITATION"
                elif res.verdict == CitationVerdictEnum.CITATION_SUPPORTS:
                    m.citation_status = "DIRECT_SUPPORT"
                    ref_outcomes[ref.ref_id] = "DIRECT_SUPPORT"
                elif res.verdict == CitationVerdictEnum.CITATION_PARTIALLY_SUPPORTS:
                    m.citation_status = "PARTIAL_SUPPORT"
                    if ref_outcomes.get(ref.ref_id) != "DIRECT_SUPPORT":
                        ref_outcomes[ref.ref_id] = "PARTIAL_SUPPORT"
                elif res.verdict == CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT:
                    if str(getattr(res, "stance", "")).lower() == "contradicts":
                        m.citation_status = "CONTRADICTS_CLAIM"
                        if ref_outcomes.get(ref.ref_id) not in ("DIRECT_SUPPORT", "PARTIAL_SUPPORT"):
                            ref_outcomes[ref.ref_id] = "CONTRADICTS_CLAIM"
                    else:
                        m.citation_status = "NO_DIRECT_SUPPORT"
                        ref_outcomes.setdefault(ref.ref_id, "NO_DIRECT_SUPPORT")
                else:
                    m.citation_status = "SOURCE_UNAVAILABLE"
                    if m.source_availability == "INVALID_DOI_OR_URL":
                        ref_outcomes.setdefault(ref.ref_id, "INVALID_DOI_OR_URL")
                    else:
                        ref_outcomes.setdefault(ref.ref_id, "SOURCE_UNAVAILABLE")

        # Unique-reference accounting (never double-counted across multiple claims)
        valid_refs = sum(1 for v in ref_outcomes.values() if v in ("DIRECT_SUPPORT", "PARTIAL_SUPPORT"))
        contradicted_refs = sum(1 for v in ref_outcomes.values() if v == "CONTRADICTS_CLAIM")
        no_direct_support_refs = sum(1 for v in ref_outcomes.values() if v == "NO_DIRECT_SUPPORT")
        unresolved_refs = sum(1 for v in ref_outcomes.values() if v == "SOURCE_UNAVAILABLE")
        requires_review_refs = sum(
            1 for e in bib_entries
            if e.ref_id not in ref_outcomes
        )
        recognized_id_refs = sum(
            1 for e in bib_entries
            if e.doi or e.url or e.identifier_type in ("rfc", "arxiv", "pmid", "isbn", "issn")
        )
        missing_markers: set[str] = set()
        for m in mappings.values():
            if m.citation_status == "MISSING_REFERENCE":
                missing_markers.update(m.citation_markers)

        invalid_refs = (
            sum(1 for v in ref_outcomes.values() if v in ("INVALID_DOI_OR_URL", "MISMATCHED_CITATION"))
            + len(missing_markers)
        )

        uncited_claims = sum(1 for m in mappings.values() if m.citation_status == "UNCITED")
        return {
            "pageCount": doc.page_count,
            "layoutMode": getattr(doc, "layout_mode", "single-column"),
            "ocrUsed": doc.ocr_used,
            "ocrAvailable": getattr(doc, "ocr_available", False),
            "pageQualityScores": {
                str(k): v for k, v in (getattr(doc, "page_quality_scores", {}) or {}).items()
            },
            "extractionMs": getattr(doc, "extraction_ms", 0),
            "ocrMs": getattr(doc, "ocr_ms", 0),
            "extractionWarnings": doc.warnings,
            "referencesCount": len(bib_entries),
            "recognizedIdentifierCount": recognized_id_refs,
            "resolvedReferencesCount": len(ref_resolved),
            "validReferences": valid_refs,
            "noDirectSupportReferences": no_direct_support_refs,
            "contradictedReferences": contradicted_refs,
            "invalidReferences": invalid_refs,
            "unresolvedReferencesCount": unresolved_refs,
            "requiresReviewReferencesCount": requires_review_refs,
            "missingReferencesCount": len(missing_markers),
            "uncitedClaimsCount": uncited_claims,
            "bibliography": [e.model_dump() for e in bib_entries],
            "claimMappings": {k: v.model_dump() for k, v in mappings.items()},
        }
