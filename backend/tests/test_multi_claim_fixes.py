import json
from types import SimpleNamespace
from unittest.mock import AsyncMock

import pytest
from backend.app.services.firestore_service import FirestoreService
from backend.app.services.verification_worker import run_verification_job_async
from backend.app.verification.comparator import LLMPassageComparator
from backend.app.verification.confidence_engine import calculate_confidence_score
from backend.app.verification.conflict_detector import ConflictAnalysis
from backend.app.verification.explainer import VerdictExplainer
from backend.app.verification.llm.fake_llm import FakeLLM
from backend.app.verification.llm.openai_provider import OpenAIProvider
from backend.app.verification.models import (
    ExtractedClaim,
    StanceEnum,
    VerdictEnum,
    VerdictResult,
)
from backend.app.verification.pipeline import (
    ClaimVerificationDetail,
    aggregate_overall_verdict,
)
from backend.app.verification.retrieval.models import Passage
from backend.app.verification.retrieval.orchestrator import RetrievalOrchestrator
from backend.app.verification.temporal import TemporalAnalysis


@pytest.mark.asyncio
async def test_quote_validation_accepts_harmless_normalization_and_rejects_fabricated():
    passage_text = (
        "The Earth’s orbit—about 149.6 million km from the Sun\u2014is nearly circular "
        "at 100\u00b0C reference."
    )
    passage = Passage(
        source_name="NASA",
        title="Earth Orbit",
        url="https://nasa.gov/earth",
        text_passage=passage_text,
        provider="web",
    )
    claim = ExtractedClaim(
        id="CLM-001",
        original_claim="Earth orbits the Sun.",
        start_offset=0,
        end_offset=21,
    )

    # Harmless differences: straight apostrophe, ASCII hyphen, extra spaces, trailing comma, lowercase
    valid_llm = FakeLLM(
        default_response=json.dumps({
            "stance": "supports",
            "quote": "  the earth's orbit-about 149.6 million km from the sun-is nearly circular, ",
            "explanation": "Confirms Earth's orbit around the Sun.",
        })
    )
    comp = LLMPassageComparator(valid_llm)
    res_ok = await comp.compare(claim, passage)
    assert res_ok.stance == StanceEnum.SUPPORTS
    assert res_ok.quote_valid is True

    # Fabricated quote not in passage
    bad_llm = FakeLLM(
        default_response=json.dumps({
            "stance": "supports",
            "quote": "Earth revolves around Mars every 365 days.",
            "explanation": "Fabricated.",
        })
    )
    res_bad = await LLMPassageComparator(bad_llm).compare(claim, passage)
    assert res_bad.stance == StanceEnum.NEUTRAL
    assert res_bad.quote_valid is False
    assert "[Quote Verification Failed]" in res_bad.explanation


@pytest.mark.asyncio
async def test_explainer_validation_allows_negated_terms_and_catches_contradictions():
    claim = ExtractedClaim(
        id="CLM-001",
        original_claim="The Sun is a planet.",
        start_offset=0,
        end_offset=20,
    )
    _, breakdown = calculate_confidence_score([], VerdictEnum.CONTRADICTED)
    verdict = VerdictResult(
        claim_id="CLM-001",
        verdict=VerdictEnum.CONTRADICTED,
        support_score=0.0,
        contradiction_score=0.85,
        margin=-0.85,
        reason="Refuted",
        confidence=0.8,
        breakdown=breakdown,
    )
    conflict = ConflictAnalysis(
        has_conflict=False,
        supporting_count=0,
        contradicting_count=2,
        neutral_count=0,
        stronger_side="contradicting",
        conflict_summary="No conflict",
    )
    temporal = TemporalAnalysis(
        claim_time_frame="timeless",
        is_present_tense_or_current=True,
        is_outdated=False,
    )

    # Valid explanation containing "not accurate" must NOT be discarded
    ok_llm = FakeLLM(
        default_response="The claim is contradicted because the assertion is not accurate; the Sun is a star."
    )
    text_ok = await VerdictExplainer(ok_llm).explain_verdict(claim, verdict, conflict, temporal, ["Sun is a star"])
    assert "not accurate" in text_ok

    # Contradicting explanation ("is true") MUST fall back to deterministic template
    bad_llm = FakeLLM(
        default_response="This claim is true and proven accurate."
    )
    text_fallback = await VerdictExplainer(bad_llm).explain_verdict(claim, verdict, conflict, temporal, ["Sun is a star"])
    assert "labeled CONTRADICTED" in text_fallback


def test_overall_verdict_aggregation_rules():
    _, breakdown = calculate_confidence_score([], VerdictEnum.SUPPORTED)

    def make_detail(cid: str, v: VerdictEnum) -> ClaimVerificationDetail:
        return ClaimVerificationDetail(
            claim=ExtractedClaim(id=cid, original_claim=cid, start_offset=0, end_offset=5),
            verdict_result=VerdictResult(
                claim_id=cid,
                verdict=v,
                support_score=0.8 if v == VerdictEnum.SUPPORTED else 0.0,
                contradiction_score=0.8 if v == VerdictEnum.CONTRADICTED else 0.0,
                margin=0.0,
                reason="test",
                confidence=0.8,
                breakdown=breakdown,
            ),
            evidence_items=[],
            conflict_analysis=ConflictAnalysis(
                has_conflict=False,
                supporting_count=0,
                contradicting_count=0,
                neutral_count=0,
                stronger_side="none",
                conflict_summary="none",
            ),
            temporal_analysis=TemporalAnalysis(
                claim_time_frame="timeless",
                is_present_tense_or_current=True,
                is_outdated=False,
            ),
            explanation="test",
        )

    assert aggregate_overall_verdict([]) == VerdictEnum.UNSUPPORTED
    assert aggregate_overall_verdict([make_detail("1", VerdictEnum.SUPPORTED)]) == VerdictEnum.SUPPORTED
    assert aggregate_overall_verdict([make_detail("1", VerdictEnum.CONTRADICTED)]) == VerdictEnum.CONTRADICTED
    assert (
        aggregate_overall_verdict([
            make_detail("1", VerdictEnum.SUPPORTED),
            make_detail("2", VerdictEnum.CONTRADICTED),
        ])
        == VerdictEnum.UNSUPPORTED
    )


class _ScopedMockProvider:
    provider_name = "mock_scoped"

    async def search(self, query: str, limit: int = 5):
        if "Water" in query or "boils" in query:
            return [
                Passage(
                    source_name="NIST",
                    title="Water Boiling Point",
                    url="https://nist.gov/water",
                    text_passage="Pure water boils at 100 degrees Celsius at sea level.",
                    provider="mock_scoped",
                )
            ]
        return [
            Passage(
                source_name="NASA",
                title="Our Star the Sun",
                url="https://nasa.gov/sun",
                text_passage="The Sun is a star, not a planet, at the center of the Solar System.",
                provider="mock_scoped",
            )
        ]


@pytest.mark.asyncio
async def test_multi_claim_job_with_sdk_mocked_openai_provider():
    FirestoreService.reset_in_memory_store()
    provider = OpenAIProvider(api_key="test-key", model="gemini-2.5-flash")

    sdk_responses = [
        # 1. Claim extraction (2 claims, self-contained)
        json.dumps({
            "claims": [
                {"claim": "Water boils at 100°C at sea level.", "original_span": "Water boils at 100°C at sea level."},
                {"claim": "The Sun is a planet.", "original_span": "The Sun is a planet."},
            ]
        }),
        # 2. Comparator for claim 1
        json.dumps({
            "stance": "supports",
            "quote": "Pure water boils at 100 degrees Celsius at sea level.",
            "explanation": "Confirms boiling point.",
        }),
        # 3. Comparator for claim 2
        json.dumps({
            "stance": "contradicts",
            "quote": "The Sun is a star, not a planet",
            "explanation": "Refutes that the Sun is a planet.",
        }),
    ]
    idx = {"i": 0}

    async def fake_create(**kwargs):
        content = sdk_responses[idx["i"]]
        idx["i"] += 1
        return SimpleNamespace(
            choices=[SimpleNamespace(message=SimpleNamespace(content=content))],
            usage=SimpleNamespace(prompt_tokens=10, completion_tokens=10),
        )

    provider._client = SimpleNamespace(
        chat=SimpleNamespace(completions=SimpleNamespace(create=AsyncMock(side_effect=fake_create)))
    )

    fs = FirestoreService.get_instance()
    v_id = "verif-multi-sdk"
    j_id = "job-multi-sdk"
    u_id = "user-sdk"
    fs.create_verification({"id": v_id, "ownerId": u_id, "text": "Water boils at 100°C at sea level. The Sun is a planet."})
    fs.create_job({"jobId": j_id, "verificationId": v_id, "ownerId": u_id})

    await run_verification_job_async(
        job_id=j_id,
        verification_id=v_id,
        user_id=u_id,
        text="Water boils at 100°C at sea level. The Sun is a planet.",
        llm=provider,
        retrieval=RetrievalOrchestrator(providers=[_ScopedMockProvider()]),
    )

    verif = fs.get_verification(v_id, owner_id=u_id)
    assert verif["status"] == "COMPLETED"
    assert verif["claimCount"] == 2
    assert verif["supportedCount"] == 1
    assert verif["contradictedCount"] == 1
    assert verif["unsupportedCount"] == 0
    assert verif["verdict"] == "UNSUPPORTED"

    claims = fs.list_claims(v_id, owner_id=u_id)
    assert len(claims) == 2
    by_id = {c["id"]: c for c in claims}
    assert by_id["CLM-001"]["verdict"] == "SUPPORTED"
    assert by_id["CLM-001"]["supportingPassages"][0]["url"] == "https://nist.gov/water"
    assert by_id["CLM-002"]["verdict"] == "CONTRADICTED"
    assert by_id["CLM-002"]["contradictingPassages"][0]["url"] == "https://nasa.gov/sun"
    FirestoreService.reset_in_memory_store()
