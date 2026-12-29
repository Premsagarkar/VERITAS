"""
VERITAS Stage-by-Stage & Per-Claim Pipeline Debug Script.

Usage (from repo root with PYTHONPATH=.):
    python backend/scripts/debug_pipeline.py path/to/file.pdf
    python backend/scripts/debug_pipeline.py --text "Water boils at 100 C at sea level."
"""
import argparse
import asyncio
import json
import os
import sys

from backend.app.services.citation_service import CitationService
from backend.app.services.document_citation_mapper import DocumentCitationMapper
from backend.app.services.document_processor import DocumentProcessor
from backend.app.verification.llm.factory import get_llm_provider
from backend.app.verification.pipeline import VerificationPipeline


async def run_debug(file_path: str | None, text_input: str | None) -> None:
    doc = None
    if file_path:
        with open(file_path, "rb") as f:
            raw = f.read()
        print("=== STAGE 1: DOCUMENT EXTRACTION ===")
        doc = DocumentProcessor.extract_structured_document(os.path.basename(file_path), raw)
        print(
            json.dumps(
                {
                    "docType": doc.doc_type,
                    "pageCount": doc.page_count,
                    "layoutMode": doc.layout_mode,
                    "ocrUsed": doc.ocr_used,
                    "ocrAvailable": doc.ocr_available,
                    "segmentsCount": len(doc.segments),
                    "dois": doc.dois,
                    "urls": doc.urls,
                    "warnings": doc.warnings,
                    "fullTextChars": len(doc.full_text),
                    "claimExtractionChars": len(doc.claim_extraction_text or ""),
                },
                indent=2,
            )
        )
        bib = DocumentCitationMapper.parse_bibliography(doc)
        print(f"\n=== STAGE 2: BIBLIOGRAPHY ({len(bib)} entries) ===")
        for b in bib:
            print(f"  [{b.ref_id}] type={b.identifier_type} doi={b.doi} url={b.url} | {b.raw_text[:100]}")
        analysis_text = doc.claim_extraction_text or doc.full_text
    else:
        analysis_text = text_input or ""

    print(f"\n=== STAGE 3: VERIFICATION PIPELINE (input chars={len(analysis_text)}) ===")
    llm = get_llm_provider()
    pipeline = VerificationPipeline(llm_provider=llm)
    result = await pipeline.run(analysis_text)
    print(
        json.dumps(
            {
                "overallVerdict": result.overall_verdict.value,
                "overallConfidence": result.overall_confidence,
                "claimsCount": result.claims_count,
                "supported": result.supported_count,
                "contradicted": result.contradicted_count,
                "unsupported": result.unsupported_count,
                "rateLimited": result.rate_limited_count,
                "duplicatesRemoved": result.duplicates_removed,
                "nonFactualFilteredCount": result.non_factual_filtered_count,
                "durationMs": result.duration_ms,
            },
            indent=2,
        )
    )

    if doc is not None:
        mapper = DocumentCitationMapper(citation_service=CitationService())
        claims = [cd.claim for cd in result.claim_details]
        mapping = await mapper.map_and_verify_claims(doc, claims, verify_online=True)
        print("\n=== STAGE 4: CITATION MAPPING & ACCOUNTING ===")
        print(
            json.dumps(
                {k: v for k, v in mapping.items() if k not in ("bibliography", "claimMappings")},
                indent=2,
            )
        )
        claim_map = mapping.get("claimMappings", {})
    else:
        claim_map = {}

    print("\n=== STAGE 5: PER-CLAIM OUTPUT ===")
    for cd in result.claim_details:
        cm = claim_map.get(cd.claim.id, {})
        print(
            f"- {cd.claim.id} [{cd.claim.claim_type}] verdict={cd.verdict_result.verdict.value} "
            f"conf={cd.verdict_result.confidence} conflict={cd.conflict_analysis.has_conflict} "
            f"cite={cm.get('citation_status', 'N/A')} avail={cm.get('source_availability', 'N/A')}\n"
            f"  Claim: {cd.claim.original_claim}\n"
            f"  Evidence items: {len(cd.evidence_items)} | Reason: {cd.verdict_result.reason}"
        )


def main() -> None:
    parser = argparse.ArgumentParser(description="VERITAS pipeline debugger")
    parser.add_argument("file", nargs="?", help="Path to PDF/DOCX/TXT document")
    parser.add_argument("--text", help="Raw text input")
    args = parser.parse_args()
    if not args.file and not args.text:
        parser.print_help()
        sys.exit(1)
    asyncio.run(run_debug(args.file, args.text))


if __name__ == "__main__":
    main()
