import asyncio
import hashlib
from typing import Any, Optional

from backend.app.core.config import settings
from backend.app.core.database import SessionLocal
from backend.app.core.logging import logger
from backend.app.repositories.job_repository import JobRepository
from backend.app.services.firestore_service import FirestoreService
from backend.app.verification.comparator import StanceEnum
from backend.app.verification.llm.anthropic_provider import AnthropicProvider
from backend.app.verification.llm.base import LLMProvider
from backend.app.verification.pipeline import PipelineStage, StageEvent, VerificationPipeline
from backend.app.verification.retrieval.orchestrator import RetrievalOrchestrator


def _word_safe_excerpt(text: str, max_len: int = 240) -> str:
    clean = " ".join((text or "").split())
    if len(clean) <= max_len:
        return clean
    clipped = clean[:max_len]
    for sep in (". ", "! ", "? "):
        idx = clipped.rfind(sep)
        if idx >= max_len // 2:
            return clipped[: idx + 1].strip()
    last_space = clipped.rfind(" ")
    if last_space > 0:
        clipped = clipped[:last_space]
    return clipped.rstrip(" ,;:-") + "..."


def _select_quote(e) -> str:
    vq = (getattr(e, "verbatim_quote", "") or "").strip()
    if vq:
        return vq
    return _word_safe_excerpt(getattr(e, "passage_text", ""), 240)


def _map_stage_to_job_status(stage: PipelineStage) -> tuple[str, str, float]:
    """Returns (status, default_message, progress_percent)."""
    mapping = {
        PipelineStage.PREPARING: ("PROCESSING", "Preparing verification...", 5.0),
        PipelineStage.EXTRACTING_CLAIMS: ("PROCESSING", "Extracting atomic claims from text...", 20.0),
        PipelineStage.RESOLVING_CONTEXT: ("PROCESSING", "Resolving entity and context references...", 35.0),
        PipelineStage.SEARCHING_EVIDENCE: ("RETRIEVING_EVIDENCE", "Searching multi-provider evidence sources...", 50.0),
        PipelineStage.CHECKING_CONTRADICTIONS: ("ANALYZING", "Evaluating evidence stance and quote validation...", 70.0),
        PipelineStage.ANALYZING_SOURCES: ("ANALYZING", "Analyzing source authority, conflicts, and dates...", 85.0),
        PipelineStage.GENERATING_REPORT: ("ANALYZING", "Synthesizing verdict explanations and confidence...", 95.0),
        PipelineStage.COMPLETED: ("COMPLETED", "Verification completed successfully", 100.0),
        PipelineStage.FAILED: ("FAILED", "Verification failed", 100.0),
    }
    return mapping.get(stage, ("PROCESSING", "Processing...", 10.0))


async def run_verification_job_async(
    job_id: str,
    verification_id: str,
    user_id: str,
    text: str,
    title: Optional[str] = None,
    context: Optional[str] = None,
    llm: Optional[LLMProvider] = None,
    retrieval: Optional[RetrievalOrchestrator] = None,
    structured_document: Optional[Any] = None,
):
    """
    Asynchronous executor for verification jobs.
    Runs the complete VerificationPipeline, emits stage updates to PostgreSQL and Firestore,
    and saves claims and sources subcollections upon completion.
    """
    firestore_service = FirestoreService.get_instance()
    db = SessionLocal()
    job_repo = JobRepository(db)

    try:
        if llm:
            llm_client = llm
        elif settings.is_testing:
            from backend.app.verification.llm.fake_llm import FakeLLM
            llm_client = FakeLLM(default_response='{"claims": []}')
        else:
            from backend.app.verification.llm.factory import get_llm_provider
            llm_client = get_llm_provider()

        if retrieval:
            orchestrator = retrieval
        elif settings.is_testing:
            orchestrator = RetrievalOrchestrator(providers=[])
        else:
            orchestrator = RetrievalOrchestrator()

        def stage_callback(event: StageEvent):
            if event.stage == PipelineStage.COMPLETED:
                # Keep job in ANALYZING until claims, sources, and root verification are persisted.
                status_val, default_msg, progress_val = (
                    "ANALYZING",
                    "Saving verification claims and sources...",
                    98.0,
                )
            else:
                status_val, default_msg, progress_val = _map_stage_to_job_status(event.stage)
            msg = event.message or default_msg

            # 1. Update Firestore Job mirror
            firestore_service.update_job(
                job_id,
                {
                    "status": status_val,
                    "stage": event.stage.value,
                    "stageMessage": msg,
                    "progress": progress_val,
                },
            )

            # 2. Update PostgreSQL Job record
            try:
                job = job_repo.get_by_id(job_id)
                if job:
                    job_repo.update_job_status(
                        job,
                        status=status_val,
                        stage=event.stage.value,
                        stage_message=msg,
                        progress=progress_val,
                    )
            except Exception as db_err:
                logger.warning(f"Error updating DB job status during stage change: {db_err}")

        pipeline = VerificationPipeline(
            llm_provider=llm_client,
            retrieval_orchestrator=orchestrator,
        )

        # Run pipeline
        result = await pipeline.run(
            text=text,
            job_id=job_id,
            on_stage_event=stage_callback,
        )

        # Optional Phase 2 Document Citation & Location Mapping
        doc_mapping_summary = None
        if structured_document is not None and result.claim_details:
            try:
                from backend.app.services.citation_service import CitationService
                from backend.app.services.document_citation_mapper import DocumentCitationMapper
                from backend.app.verification.comparator import LLMPassageComparator

                mapper = DocumentCitationMapper(
                    citation_service=CitationService(comparator=LLMPassageComparator(llm_client))
                )
                doc_mapping_summary = await mapper.map_and_verify_claims(
                    doc=structured_document,
                    claims=[cd.claim for cd in result.claim_details],
                    verify_online=not settings.is_testing,
                )
            except Exception as map_err:
                logger.warning(f"Document citation mapping warning for job {job_id}: {map_err}")

        # 1. Save claims subcollection
        for cd in result.claim_details:
            supp_passages = [
                {
                    "sourceName": e.source_title or "Evidence Source",
                    "title": e.source_title,
                    "url": e.source_url,
                    "publishedDate": e.published_date.isoformat() if e.published_date else None,
                    "quote": _select_quote(e),
                    "explanation": e.explanation,
                    "authorityScore": round(e.source_quality, 3),
                    "qualityScore": round(e.source_quality, 3),
                }
                for e in cd.evidence_items
                if e.stance == StanceEnum.SUPPORTS
            ]
            contra_passages = [
                {
                    "sourceName": e.source_title or "Evidence Source",
                    "title": e.source_title,
                    "url": e.source_url,
                    "publishedDate": e.published_date.isoformat() if e.published_date else None,
                    "quote": _select_quote(e),
                    "explanation": e.explanation,
                    "authorityScore": round(e.source_quality, 3),
                    "qualityScore": round(e.source_quality, 3),
                }
                for e in cd.evidence_items
                if e.stance == StanceEnum.CONTRADICTS
            ]
            neutral_passages = [
                e for e in cd.evidence_items if e.stance == StanceEnum.NEUTRAL
            ]

            claim_map = (
                (doc_mapping_summary or {}).get("claimMappings", {}).get(cd.claim.id)
                if doc_mapping_summary
                else None
            )
            claim_data = {
                "id": cd.claim.id,
                "verificationId": verification_id,
                "ownerId": user_id,
                "originalClaim": cd.claim.original_claim,
                "resolvedClaim": cd.claim.rewritten_claim or cd.claim.original_claim,
                "verdict": cd.verdict_result.verdict.value,
                "confidenceScore": round(cd.verdict_result.confidence, 4),
                "pageNumber": claim_map.get("page_number") if claim_map else None,
                "paragraphIndex": claim_map.get("paragraph_index") if claim_map else None,
                "citationMarkers": claim_map.get("citation_markers", []) if claim_map else [],
                "citationStatus": claim_map.get("citation_status") if claim_map else None,
                "sourceAvailability": claim_map.get("source_availability") if claim_map else None,
                "citationSourceUrl": claim_map.get("citation_source_url") if claim_map else None,
                "supportingSourcesCount": len(supp_passages),
                "contradictingSourcesCount": len(contra_passages),
                "neutralSourcesCount": len(neutral_passages),
                "supportingPassages": supp_passages,
                "contradictingPassages": contra_passages,
                "conflict": (
                    {
                        "conflictDetected": cd.conflict_analysis.has_conflict,
                        "supportingCount": cd.conflict_analysis.supporting_count,
                        "contradictingCount": cd.conflict_analysis.contradicting_count,
                        "strongerSide": cd.conflict_analysis.stronger_side,
                        "authorityComparison": f"Support: {cd.conflict_analysis.supporting_authority_avg:.2f}, Refute: {cd.conflict_analysis.contradicting_authority_avg:.2f}",
                        "remainingUncertainty": cd.conflict_analysis.remaining_uncertainty,
                        "summary": cd.conflict_analysis.conflict_summary,
                    }
                    if cd.conflict_analysis
                    else None
                ),
                "claimType": getattr(cd.claim, "claim_type", "factual"),
                "duplicateCount": getattr(cd.claim, "duplicate_count", 0),
                "duplicateLocations": getattr(cd.claim, "duplicate_locations", []),
                "temporal": (
                    {
                        "claimTimeframe": cd.temporal_analysis.claim_time_frame,
                        "isCurrentClaim": cd.temporal_analysis.is_present_tense_or_current,
                        "outdatedFlag": cd.temporal_analysis.is_outdated,
                        "explanation": cd.temporal_analysis.outdated_explanation,
                    }
                    if cd.temporal_analysis
                    else None
                ),
                "explanation": (
                    f"{cd.explanation} [Citation check: Claim is supported by independent external evidence, "
                    f"but the cited reference status is {claim_map.get('citation_status')}.]"
                    if claim_map
                    and cd.verdict_result.verdict.value == "SUPPORTED"
                    and claim_map.get("citation_status") in ("SOURCE_UNAVAILABLE", "MISSING_REFERENCE", "NO_DIRECT_SUPPORT")
                    else cd.explanation
                ),
            }
            firestore_service.add_claim(verification_id, claim_data)

        # 2. Collect & Save unique sources subcollection
        seen_urls = {}
        for cd in result.claim_details:
            for e in cd.evidence_items:
                url = e.source_url
                if url not in seen_urls:
                    source_id = hashlib.md5(url.encode()).hexdigest()[:16]
                    seen_urls[url] = {
                        "id": source_id,
                        "verificationId": verification_id,
                        "ownerId": user_id,
                        "sourceName": e.source_title or "Source",
                        "title": e.source_title,
                        "url": url,
                        "publishedDate": e.published_date.isoformat() if e.published_date else None,
                        "provider": "Evidence Index",
                        "sourceType": "Documented Evidence",
                        "authorityScore": round(e.source_quality, 3),
                        "qualityScore": round(e.source_quality, 3),
                        "reliabilityRationale": "Verified through standard corroboration.",
                        "stances": [],
                    }
                seen_urls[url]["stances"].append(
                    {
                        "claimId": cd.claim.id,
                        "stance": e.stance.value,
                        "quote": _select_quote(e),
                    }
                )

        for src in seen_urls.values():
            firestore_service.add_source(verification_id, src)

        # 3. Update root Verification document
        generated_title = title or (text[:60] + "..." if len(text) > 60 else text)
        has_conflict = any(
            cd.conflict_analysis and cd.conflict_analysis.has_conflict
            for cd in result.claim_details
        )
        conflict_count = sum(
            1 for cd in result.claim_details
            if cd.conflict_analysis and cd.conflict_analysis.has_conflict
        )
        has_temporal = any(
            cd.temporal_analysis and cd.temporal_analysis.is_outdated
            for cd in result.claim_details
        )
        temporal_count = sum(
            1 for cd in result.claim_details
            if cd.temporal_analysis and cd.temporal_analysis.is_outdated
        )

        overall_expl = "; ".join([cd.explanation for cd in result.claim_details if cd.explanation])
        if not overall_expl and result.claims_count == 0 and result.warnings:
            overall_expl = result.warnings[0]

        verif_updates = {
            "title": generated_title,
            "status": "COMPLETED",
            "verdict": result.overall_verdict.value,
            "confidenceScore": round(result.overall_confidence, 4),
            "claimCount": result.claims_count,
            "supportedCount": result.supported_count,
            "contradictedCount": result.contradicted_count,
            "unsupportedCount": result.unsupported_count,
            "rateLimitedCount": result.rate_limited_count,
            "evidenceCoverage": round(result.evidence_coverage_pct, 2),
            "explanation": overall_expl or "Verification completed.",
            "conflict": has_conflict,
            "conflictCount": conflict_count,
            "temporal": has_temporal,
            "temporalCount": temporal_count,
            "documentSummary": (
                {
                    "pageCount": doc_mapping_summary.get("pageCount"),
                    "layoutMode": doc_mapping_summary.get("layoutMode"),
                    "ocrUsed": doc_mapping_summary.get("ocrUsed"),
                    "ocrAvailable": doc_mapping_summary.get("ocrAvailable"),
                    "extractionMs": doc_mapping_summary.get("extractionMs"),
                    "ocrMs": doc_mapping_summary.get("ocrMs"),
                    "pageQualityScores": doc_mapping_summary.get("pageQualityScores"),
                    "referencesCount": doc_mapping_summary.get("referencesCount"),
                    "recognizedIdentifierCount": doc_mapping_summary.get("recognizedIdentifierCount", 0),
                    "resolvedReferencesCount": doc_mapping_summary.get("resolvedReferencesCount", 0),
                    "validReferences": doc_mapping_summary.get("validReferences"),
                    "noDirectSupportReferences": doc_mapping_summary.get("noDirectSupportReferences"),
                    "contradictedReferences": doc_mapping_summary.get("contradictedReferences", 0),
                    "invalidReferences": doc_mapping_summary.get("invalidReferences"),
                    "unresolvedReferencesCount": doc_mapping_summary.get("unresolvedReferencesCount", 0),
                    "requiresReviewReferencesCount": doc_mapping_summary.get("requiresReviewReferencesCount", 0),
                    "missingReferencesCount": doc_mapping_summary.get("missingReferencesCount", 0),
                    "uncitedClaimsCount": doc_mapping_summary.get("uncitedClaimsCount"),
                    "duplicatesRemoved": getattr(result, "duplicates_removed", 0),
                    "nonFactualFilteredCount": getattr(result, "non_factual_filtered_count", 0),
                    "nonFactualClaims": getattr(result, "non_factual_claims", []),
                    "claimCount": result.claims_count,
                    "supportedCount": result.supported_count,
                    "contradictedCount": result.contradicted_count,
                    "unsupportedCount": result.unsupported_count,
                    "extractionWarnings": doc_mapping_summary.get("extractionWarnings", []),
                }
                if doc_mapping_summary
                else None
            ),
        }
        firestore_service.update_verification(verification_id, verif_updates)

        # 4. Update Job records
        firestore_service.update_job(
            job_id,
            {
                "status": "COMPLETED",
                "stage": PipelineStage.COMPLETED.value,
                "stageMessage": "Verification completed successfully",
                "progress": 100.0,
                "verdict": result.overall_verdict.value,
                "confidenceScore": round(result.overall_confidence, 4),
                "claimsCount": result.claims_count,
            },
        )

        job = job_repo.get_by_id(job_id)
        if job:
            job_repo.update_job_status(
                job,
                status="COMPLETED",
                stage=PipelineStage.COMPLETED.value,
                stage_message="Verification completed successfully",
                progress=100.0,
                verdict=result.overall_verdict.value,
                confidence_score=round(result.overall_confidence, 4),
                claims_count=result.claims_count,
            )

    except Exception as e:
        logger.error(f"Verification worker error for job {job_id}: {e}", exc_info=True)
        err_msg = str(e)
        firestore_service.update_job(
            job_id,
            {
                "status": "FAILED",
                "stage": PipelineStage.FAILED.value,
                "stageMessage": f"Failed: {err_msg}",
                "progress": 100.0,
                "errorMessage": err_msg,
            },
        )
        firestore_service.update_verification(
            verification_id,
            {
                "status": "FAILED",
                "errorMessage": err_msg,
            },
        )
        try:
            job = job_repo.get_by_id(job_id)
            if job:
                job_repo.update_job_status(
                    job,
                    status="FAILED",
                    stage=PipelineStage.FAILED.value,
                    stage_message=f"Failed: {err_msg}",
                    progress=100.0,
                    error_message=err_msg,
                )
        except Exception as db_err:
            logger.error(f"Failed to update failed job status in DB: {db_err}")

    finally:
        db.close()


def run_verification_job(
    job_id: str,
    verification_id: str,
    user_id: str,
    text: str,
    title: Optional[str] = None,
    context: Optional[str] = None,
    structured_document: Optional[Any] = None,
):
    """Sync wrapper for FastAPI BackgroundTasks."""
    asyncio.run(
        run_verification_job_async(
            job_id=job_id,
            verification_id=verification_id,
            user_id=user_id,
            text=text,
            title=title,
            context=context,
            structured_document=structured_document,
        )
    )
