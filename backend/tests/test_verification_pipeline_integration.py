import json

import pytest
from backend.app.verification.llm.fake_llm import FakeLLM
from backend.app.verification.models import VerdictEnum
from backend.app.verification.pipeline import PipelineStage, StageEvent, VerificationPipeline
from backend.app.verification.retrieval.models import Passage
from backend.app.verification.retrieval.orchestrator import RetrievalOrchestrator


class MockEvidenceProvider:
    provider_name = "mock_provider"

    async def search(self, query: str, limit: int = 5):
        return [
            Passage(
                source_name="NASA Official",
                title="JWST Launch Milestone",
                url="https://nasa.gov/jwst-launch",
                text_passage="The James Webb Space Telescope was launched on December 25, 2021 and successfully reached the Sun-Earth L2 Lagrange point.",
                provider="mock_provider",
            )
        ]


@pytest.mark.asyncio
async def test_verification_pipeline_full_integration():
    # Sequence of responses for FakeLLM:
    # 1. Claim extraction
    extract_resp = json.dumps({
        "claims": [
            {
                "claim": "The James Webb Space Telescope was launched in December 2021.",
                "original_span": "The James Webb Space Telescope was launched in December 2021.",
                "category": "scientific",
                "checkable": True,
            },
            {
                "claim": "The telescope orbits at the L2 Lagrange point.",
                "original_span": "It orbits the Sun at the second Lagrange point (L2).",
                "category": "scientific",
                "checkable": True,
            },
        ]
    })

    # 2. Entity resolution for Claim 2 only (Claim 1 is already self-contained)
    resolve_resp_2 = json.dumps({
        "rewritten_claim": "The James Webb Space Telescope orbits the Sun at the second Lagrange point (L2).",
        "resolved_entities": [{"term": "It", "resolved_to": "The James Webb Space Telescope"}],
        "resolution_notes": "Resolved 'It' to 'The James Webb Space Telescope'",
    })

    # 3. Comparator for Claim 1
    compare_resp_1 = json.dumps({
        "stance": "supports",
        "quote": "launched on December 25, 2021",
        "explanation": "Confirms the exact December 2021 launch date.",
    })

    # 4. Comparator for Claim 2
    compare_resp_2 = json.dumps({
        "stance": "supports",
        "quote": "successfully reached the Sun-Earth L2 Lagrange point",
        "explanation": "Confirms the L2 Lagrange orbit point.",
    })

    fake_llm = FakeLLM(
        response_queue=[
            extract_resp,
            compare_resp_1,
            compare_resp_2,
        ]
    )

    orchestrator = RetrievalOrchestrator(providers=[MockEvidenceProvider()])
    pipeline = VerificationPipeline(
        llm_provider=fake_llm,
        retrieval_orchestrator=orchestrator,
    )

    recorded_stages = []

    def on_stage(event: StageEvent):
        recorded_stages.append(event.stage)

    input_text = "The James Webb Space Telescope was launched in December 2021. It orbits the Sun at the second Lagrange point (L2)."

    result = await pipeline.run(
        text=input_text,
        job_id="job-test-777",
        on_stage_event=on_stage,
    )

    # Assert all stages were emitted
    assert PipelineStage.PREPARING in recorded_stages
    assert PipelineStage.EXTRACTING_CLAIMS in recorded_stages
    assert PipelineStage.RESOLVING_CONTEXT in recorded_stages
    assert PipelineStage.SEARCHING_EVIDENCE in recorded_stages
    assert PipelineStage.CHECKING_CONTRADICTIONS in recorded_stages
    assert PipelineStage.GENERATING_REPORT in recorded_stages
    assert PipelineStage.COMPLETED in recorded_stages

    # Assert Pipeline Result metrics
    assert result.job_id == "job-test-777"
    assert result.claims_count == 2
    assert result.supported_count == 2
    assert result.contradicted_count == 0
    assert result.unsupported_count == 0
    assert result.overall_verdict == VerdictEnum.SUPPORTED
    assert result.overall_confidence > 0.50
    assert result.evidence_coverage_pct == 100.0

    # Assert details
    assert len(result.claim_details) == 2
    assert result.claim_details[0].verdict_result.verdict == VerdictEnum.SUPPORTED
    assert result.claim_details[1].verdict_result.verdict == VerdictEnum.SUPPORTED
    assert "SUPPORTED" in result.claim_details[0].explanation
