import asyncio
import os
import re
import time
from datetime import datetime, timezone
from enum import Enum
from typing import Any, Callable, Dict, List, Optional

from backend.app.core.logging import logger
from backend.app.verification.claim_extractor import LLMClaimExtractor
from backend.app.verification.comparator import LLMPassageComparator
from backend.app.verification.confidence_engine import calculate_confidence_score
from backend.app.verification.conflict_detector import ConflictAnalysis, ConflictDetector
from backend.app.verification.entity_resolver import EntityResolver
from backend.app.verification.explainer import VerdictExplainer
from backend.app.verification.input_processor import InputProcessor
from backend.app.verification.llm.base import LLMProvider
from backend.app.verification.models import (
    EvidenceItem,
    ExtractedClaim,
    ProcessedInput,
    StanceEnum,
    VerdictEnum,
    VerdictResult,
)
from backend.app.verification.query_builder import QueryBuilder
from backend.app.verification.retrieval.models import Passage
from backend.app.verification.retrieval.orchestrator import RetrievalOrchestrator
from backend.app.verification.source_quality import SourceQualityEvaluator
from backend.app.verification.temporal import TemporalAnalysis, TemporalAnalyzer
from backend.app.verification.verdict_engine import evaluate_verdict
from pydantic import BaseModel, Field


class PipelineStage(str, Enum):
    PREPARING = "PREPARING"
    EXTRACTING_CLAIMS = "EXTRACTING_CLAIMS"
    RESOLVING_CONTEXT = "RESOLVING_CONTEXT"
    SEARCHING_EVIDENCE = "SEARCHING_EVIDENCE"
    CHECKING_CONTRADICTIONS = "CHECKING_CONTRADICTIONS"
    ANALYZING_SOURCES = "ANALYZING_SOURCES"
    GENERATING_REPORT = "GENERATING_REPORT"
    COMPLETED = "COMPLETED"
    FAILED = "FAILED"


class StageEvent(BaseModel):
    stage: PipelineStage
    progress: float = Field(..., ge=0.0, le=1.0)
    message: str
    timestamp: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))


class ClaimVerificationDetail(BaseModel):
    claim: ExtractedClaim
    verdict_result: VerdictResult
    evidence_items: List[EvidenceItem] = Field(default_factory=list)
    conflict_analysis: ConflictAnalysis
    temporal_analysis: TemporalAnalysis
    explanation: str


class PipelineResult(BaseModel):
    job_id: str
    input_info: ProcessedInput
    overall_verdict: VerdictEnum
    overall_confidence: float = Field(..., ge=0.0, le=1.0)
    claims_count: int
    supported_count: int
    contradicted_count: int
    unsupported_count: int
    rate_limited_count: int = 0
    evidence_coverage_pct: float = Field(..., ge=0.0, le=100.0)
    claim_details: List[ClaimVerificationDetail]
    duplicates_removed: int = 0
    non_factual_filtered_count: int = 0
    non_factual_claims: List[Dict[str, Any]] = Field(default_factory=list)
    warnings: List[str] = Field(default_factory=list)
    duration_ms: int


def aggregate_overall_verdict(claim_details: List[ClaimVerificationDetail]) -> VerdictEnum:
    """
    Deterministic document-level verdict aggregation from per-claim verdicts:
    - If no claims -> UNSUPPORTED.
    - If all claims are RATE_LIMITED -> RATE_LIMITED.
    - If any claim is CONTRADICTED and none are SUPPORTED -> CONTRADICTED.
    - If all non-rate-limited claims are SUPPORTED -> SUPPORTED.
    - If claims are mixed or all UNSUPPORTED -> UNSUPPORTED.
    """
    if not claim_details:
        return VerdictEnum.UNSUPPORTED

    supp_count = sum(1 for d in claim_details if d.verdict_result.verdict == VerdictEnum.SUPPORTED)
    contra_count = sum(1 for d in claim_details if d.verdict_result.verdict == VerdictEnum.CONTRADICTED)
    unsupp_count = sum(1 for d in claim_details if d.verdict_result.verdict == VerdictEnum.UNSUPPORTED)
    rate_limited_count = sum(1 for d in claim_details if d.verdict_result.verdict == VerdictEnum.RATE_LIMITED)

    if rate_limited_count == len(claim_details):
        return VerdictEnum.RATE_LIMITED
    if contra_count > 0 and supp_count == 0:
        return VerdictEnum.CONTRADICTED
    if supp_count > 0 and contra_count == 0 and unsupp_count == 0 and rate_limited_count == 0:
        return VerdictEnum.SUPPORTED
    return VerdictEnum.UNSUPPORTED


_AMBIGUOUS_REF_RE = re.compile(
    r"\b(it|its|they|them|their|he|him|his|she|her|this|that|these|those|"
    r"the company|the study|the report|the vaccine|the founder|the algorithm|"
    r"last year|recently|next month)\b",
    re.IGNORECASE,
)


def _needs_entity_resolution(claim: ExtractedClaim) -> bool:
    """Returns True only if claim was not already rewritten and contains ambiguous references."""
    if claim.rewritten_claim and claim.rewritten_claim.strip() != claim.original_claim.strip():
        return False
    return bool(_AMBIGUOUS_REF_RE.search(claim.original_claim))


class VerificationPipeline:
    def __init__(
        self,
        llm_provider: LLMProvider,
        retrieval_orchestrator: Optional[RetrievalOrchestrator] = None,
    ):
        self.input_processor = InputProcessor()
        self.claim_extractor = LLMClaimExtractor(llm_provider)
        self.entity_resolver = EntityResolver(llm_provider)
        self.query_builder = QueryBuilder()
        self.retrieval = retrieval_orchestrator or RetrievalOrchestrator()
        self.source_evaluator = SourceQualityEvaluator()
        self.comparator = LLMPassageComparator(llm_provider)
        self.conflict_detector = ConflictDetector()
        self.temporal_analyzer = TemporalAnalyzer()
        self.explainer = VerdictExplainer(llm_provider)

    async def run(
        self,
        text: str,
        job_id: str = "job-001",
        on_stage_event: Optional[Callable[[StageEvent], None]] = None,
    ) -> PipelineResult:
        start_time = time.perf_counter()
        warnings: List[str] = []

        def emit(stage: PipelineStage, progress: float, msg: str):
            logger.info(f"[{job_id}] [{stage.value}] ({int(progress*100)}%) - {msg}")
            if on_stage_event:
                on_stage_event(StageEvent(stage=stage, progress=progress, message=msg))

        try:
            # 1. PREPARING
            emit(PipelineStage.PREPARING, 0.05, "Validating input text and normalizing encoding...")
            processed_input = self.input_processor.process(text)

            # 2. EXTRACTING_CLAIMS
            emit(PipelineStage.EXTRACTING_CLAIMS, 0.15, "Extracting atomic factual claims...")
            t_extract = time.perf_counter()
            claims = await self.claim_extractor.extract_claims(processed_input.normalized_text)
            extract_ms = int((time.perf_counter() - t_extract) * 1000)
            dups_removed = getattr(self.claim_extractor, "last_duplicates_removed", 0)
            non_factual_list = list(getattr(self.claim_extractor, "last_filtered_non_factual", []) or [])
            logger.info(
                f"[{job_id}] [TIMING] claim_extraction={extract_ms}ms llm_calls=1 "
                f"claims={len(claims)} dups_removed={dups_removed} non_factual={len(non_factual_list)}"
            )
            if not claims:
                no_claim_msg = "No checkable factual claim found. Enter full sentences."
                emit(PipelineStage.COMPLETED, 1.0, no_claim_msg)
                duration_ms = int((time.perf_counter() - start_time) * 1000)
                return PipelineResult(
                    job_id=job_id,
                    input_info=processed_input,
                    overall_verdict=VerdictEnum.UNSUPPORTED,
                    overall_confidence=0.0,
                    claims_count=0,
                    supported_count=0,
                    contradicted_count=0,
                    unsupported_count=0,
                    evidence_coverage_pct=0.0,
                    claim_details=[],
                    duplicates_removed=dups_removed,
                    non_factual_filtered_count=len(non_factual_list),
                    non_factual_claims=non_factual_list,
                    warnings=[no_claim_msg],
                    duration_ms=duration_ms,
                )

            # 3. RESOLVING_CONTEXT
            emit(PipelineStage.RESOLVING_CONTEXT, 0.30, f"Resolving context and named entities for {len(claims)} claims...")
            t_resolve = time.perf_counter()
            resolve_llm_calls = 0
            resolved_claims: List[ExtractedClaim] = []
            for claim in claims:
                if _needs_entity_resolution(claim):
                    res = await self.entity_resolver.resolve_claim(claim, processed_input.normalized_text)
                    resolve_llm_calls += 1
                    resolved_claims.append(
                        claim.model_copy(
                            update={
                                "rewritten_claim": res.rewritten_claim,
                                "resolution_notes": res.resolution_notes,
                            }
                        )
                    )
                else:
                    resolved_claims.append(claim)
            resolve_ms = int((time.perf_counter() - t_resolve) * 1000)
            logger.info(f"[{job_id}] [TIMING] entity_resolution={resolve_ms}ms llm_calls={resolve_llm_calls}")

            # 4. SEARCHING_EVIDENCE (parallel across all claims and queries)
            emit(PipelineStage.SEARCHING_EVIDENCE, 0.45, "Retrieving evidence from Wikipedia, scholarly indexes, and web...")
            t_search = time.perf_counter()
            claim_query_tasks = []
            claim_query_refs = []
            for claim in resolved_claims:
                query_pair = self.query_builder.build_queries(claim)
                selected_queries = [query_pair.direct_query]
                if query_pair.entity_queries:
                    selected_queries.append(query_pair.entity_queries[0])
                if query_pair.contradiction_queries:
                    selected_queries.append(
                        query_pair.contradiction_queries[1]
                        if len(query_pair.contradiction_queries) > 1
                        else query_pair.contradiction_queries[0]
                    )
                for query in selected_queries[:3]:
                    claim_query_refs.append(claim.id)
                    claim_query_tasks.append(self.retrieval.retrieve_for_query(query, limit_per_provider=2))

            retrieval_results = await asyncio.gather(*claim_query_tasks)
            claim_passages: dict[str, List[Passage]] = {c.id: [] for c in resolved_claims}
            seen_urls_by_claim: dict[str, set[str]] = {c.id: set() for c in resolved_claims}
            seen_fps_by_claim: dict[str, set[str]] = {c.id: set() for c in resolved_claims}
            for cid, item in zip(claim_query_refs, retrieval_results):
                if isinstance(item, Exception):
                    warnings.append(f"Retrieval failed for {cid}: {item}")
                    continue
                passages, query_warnings = item
                for p in passages:
                    if not p.url or p.url in seen_urls_by_claim[cid]:
                        continue
                    fp = " ".join((p.text_passage or "").lower().split())[:140]
                    if fp and fp in seen_fps_by_claim[cid]:
                        continue
                    seen_urls_by_claim[cid].add(p.url)
                    if fp:
                        seen_fps_by_claim[cid].add(fp)
                    claim_passages[cid].append(p)
                warnings.extend(query_warnings)
            search_ms = int((time.perf_counter() - t_search) * 1000)
            logger.info(f"[{job_id}] [TIMING] retrieval={search_ms}ms llm_calls=0")

            # 5. CHECKING_CONTRADICTIONS & 6. ANALYZING_SOURCES (batched per claim, parallel across claims)
            emit(PipelineStage.CHECKING_CONTRADICTIONS, 0.65, "Classifying stances, validating verbatim quotes, and evaluating sources...")
            t_compare = time.perf_counter()
            max_passages_per_claim = 6
            claim_concurrency = max(1, int(os.getenv("LLM_CONCURRENCY") or 2))
            claim_sem = asyncio.Semaphore(claim_concurrency)

            async def _compare_claim(claim: ExtractedClaim):
                passages = claim_passages.get(claim.id, [])
                target_claim_str = claim.rewritten_claim or claim.original_claim
                scored_passages = [
                    (passage, self.source_evaluator.evaluate(passage, target_claim_str))
                    for passage in passages
                ]
                scored_passages.sort(
                    key=lambda item: (
                        len(item[0].text_passage.strip()) >= 80,
                        item[1].overall_quality >= 0.70,
                        item[1].directness_score,
                        item[1].overall_quality,
                    ),
                    reverse=True,
                )
                top_items = scored_passages[:max_passages_per_claim]
                if not top_items:
                    return claim.id, [], False, 0

                async with claim_sem:
                    if len(top_items) == 1:
                        comp_results = [await self.comparator.compare(claim, top_items[0][0])]
                    else:
                        comp_results = await self.comparator.compare_batch(
                            claim, [p for p, _ in top_items]
                        )

                evidence_list: List[EvidenceItem] = []
                hit_rate_limit = False
                for idx, ((passage, quality_breakdown), comp_res) in enumerate(
                    zip(top_items, comp_results), start=1
                ):
                    if comp_res.rate_limited:
                        hit_rate_limit = True
                    directness = (
                        min(quality_breakdown.directness_score, 0.35)
                        if comp_res.stance == StanceEnum.NEUTRAL
                        else quality_breakdown.directness_score
                    )
                    evidence_list.append(
                        EvidenceItem(
                            id=f"{claim.id}-EV-{idx:02d}",
                            claim_id=claim.id,
                            source_url=passage.url,
                            source_domain=self.source_evaluator._extract_domain(passage.url),
                            source_title=passage.title,
                            source_type=quality_breakdown.source_type,
                            source_quality=quality_breakdown.overall_quality,
                            directness=directness,
                            published_date=passage.published_date,
                            passage_text=passage.text_passage,
                            verbatim_quote=comp_res.verbatim_quote,
                            stance=comp_res.stance,
                            explanation=comp_res.explanation,
                        )
                    )
                return claim.id, evidence_list, hit_rate_limit, 1

            compared = await asyncio.gather(*[_compare_claim(c) for c in resolved_claims])
            claim_evidence_map = {cid: evs for cid, evs, _, _ in compared}
            claim_rate_limited = {cid: rl for cid, _, rl, _ in compared}
            compare_llm_calls = sum(calls for _, _, _, calls in compared)
            compare_ms = int((time.perf_counter() - t_compare) * 1000)
            logger.info(f"[{job_id}] [TIMING] comparator={compare_ms}ms llm_calls={compare_llm_calls}")

            # 7. GENERATING_REPORT
            emit(PipelineStage.GENERATING_REPORT, 0.85, "Synthesizing deterministic verdicts, confidence breakdowns, and explanations...")
            t_explain = time.perf_counter()
            explain_llm_calls = 0
            claim_details: List[ClaimVerificationDetail] = []
            claims_with_usable_evidence = 0

            for claim in resolved_claims:
                ev_items = claim_evidence_map.get(claim.id, [])
                if len(ev_items) > 0:
                    claims_with_usable_evidence += 1

                # Deterministic Verdict & Confidence Computation (NO LLM)
                verdict_enum, supp_s, contra_s, reason = evaluate_verdict(ev_items)
                conf_score, conf_breakdown = calculate_confidence_score(ev_items, verdict_enum)

                if claim_rate_limited.get(claim.id) and verdict_enum == VerdictEnum.UNSUPPORTED:
                    verdict_enum = VerdictEnum.RATE_LIMITED
                    conf_score = 0.0
                    reason = "Could not verify (rate limit / retrieval failed)"
                    warnings.append(f"Claim {claim.id} could not be verified due to LLM rate limit (HTTP 429).")
                elif not ev_items and warnings and verdict_enum == VerdictEnum.UNSUPPORTED:
                    verdict_enum = VerdictEnum.RATE_LIMITED
                    conf_score = 0.0
                    reason = (
                        f"Could not verify (rate limit / retrieval failed): {len(warnings)} provider request(s) failed."
                    )

                verdict_res = VerdictResult(
                    claim_id=claim.id,
                    verdict=verdict_enum,
                    support_score=supp_s,
                    contradiction_score=contra_s,
                    margin=round(supp_s - contra_s, 4),
                    reason=reason,
                    confidence=conf_score,
                    breakdown=conf_breakdown,
                )

                conflict_res = self.conflict_detector.detect_conflicts(ev_items)
                temporal_res = self.temporal_analyzer.analyze_claim(claim, ev_items)

                if verdict_enum == VerdictEnum.RATE_LIMITED:
                    explanation = "Could not verify (rate limit): LLM rate limit exceeded after retries."
                elif conflict_res.has_conflict or temporal_res.is_outdated:
                    quotes = [e.passage_text[:120] for e in ev_items if e.stance != StanceEnum.NEUTRAL]
                    explanation = await self.explainer.explain_verdict(
                        claim, verdict_res, conflict_res, temporal_res, quotes
                    )
                    explain_llm_calls += 1
                else:
                    explanation = self.explainer._deterministic_template_fallback(
                        claim, verdict_res, conflict_res, temporal_res
                    )

                claim_details.append(
                    ClaimVerificationDetail(
                        claim=claim,
                        verdict_result=verdict_res,
                        evidence_items=ev_items,
                        conflict_analysis=conflict_res,
                        temporal_analysis=temporal_res,
                        explanation=explanation,
                    )
                )

            explain_ms = int((time.perf_counter() - t_explain) * 1000)
            total_llm_calls = 1 + resolve_llm_calls + compare_llm_calls + explain_llm_calls
            logger.info(
                f"[{job_id}] [TIMING] explainer={explain_ms}ms llm_calls={explain_llm_calls} "
                f"total_llm_calls={total_llm_calls} total_ms={int((time.perf_counter() - start_time) * 1000)}"
            )

            # Overall Verdict Aggregation
            supp_count = sum(1 for d in claim_details if d.verdict_result.verdict == VerdictEnum.SUPPORTED)
            contra_count = sum(1 for d in claim_details if d.verdict_result.verdict == VerdictEnum.CONTRADICTED)
            unsupp_count = sum(1 for d in claim_details if d.verdict_result.verdict == VerdictEnum.UNSUPPORTED)
            rate_limited_count = sum(1 for d in claim_details if d.verdict_result.verdict == VerdictEnum.RATE_LIMITED)
            overall_verdict = aggregate_overall_verdict(claim_details)

            overall_conf = (
                round(sum(d.verdict_result.confidence for d in claim_details) / len(claim_details), 4)
                if claim_details
                else 0.0
            )

            coverage_pct = round((claims_with_usable_evidence / len(claims)) * 100.0, 1) if claims else 0.0

            emit(PipelineStage.COMPLETED, 1.0, f"Verification completed ({overall_verdict.value}, coverage: {coverage_pct}%).")

            duration_ms = int((time.perf_counter() - start_time) * 1000)

            return PipelineResult(
                job_id=job_id,
                input_info=processed_input,
                overall_verdict=overall_verdict,
                overall_confidence=overall_conf,
                claims_count=len(claims),
                supported_count=supp_count,
                contradicted_count=contra_count,
                unsupported_count=unsupp_count,
                rate_limited_count=rate_limited_count,
                evidence_coverage_pct=coverage_pct,
                claim_details=claim_details,
                duplicates_removed=dups_removed,
                non_factual_filtered_count=len(non_factual_list),
                non_factual_claims=non_factual_list,
                warnings=warnings,
                duration_ms=duration_ms,
            )

        except Exception as e:
            logger.error(f"Verification pipeline failed: {e}", exc_info=True)
            emit(PipelineStage.FAILED, 1.0, f"Pipeline execution failed: {str(e)}")
            raise e
