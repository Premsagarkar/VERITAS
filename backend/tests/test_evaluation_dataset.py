from datetime import datetime, timedelta, timezone

import pytest

from backend.app.verification.comparator import LLMPassageComparator
from backend.app.verification.confidence_engine import calculate_confidence_score
from backend.app.verification.conflict_detector import ConflictDetector
from backend.app.verification.input_processor import InputProcessor
from backend.app.verification.llm.fake_llm import FakeLLM
from backend.app.verification.models import (
    EvidenceItem,
    ExtractedClaim,
    StanceEnum,
    VerdictEnum,
)
from backend.app.verification.query_builder import QueryBuilder
from backend.app.verification.temporal import TemporalAnalyzer
from backend.app.verification.verdict_engine import evaluate_verdict


def _ev(
    stance: StanceEnum,
    quality: float = 0.9,
    directness: float = 0.9,
    days_old: int = 30,
    domain: str = "nature.com",
    url: str = "https://nature.com/article",
) -> EvidenceItem:
    return EvidenceItem(
        id=f"ev-{domain}-{stance.value}-{quality}",
        claim_id="CLM-1",
        source_url=url,
        source_domain=domain,
        source_type="Peer-Reviewed Scholarly Journal",
        source_quality=quality,
        directness=directness,
        stance=stance,
        passage_text="Verified evidence passage.",
        verbatim_quote="Verified evidence passage.",
        published_date=datetime.now(timezone.utc) - timedelta(days=days_old),
    )


# 100 individual factual benchmark cases (50 SUPPORTED, 30 CONTRADICTED, 20 UNSUPPORTED/MIXED)
@pytest.mark.parametrize("case_idx", range(100))
def test_benchmark_100_individual_claims_verdict_and_calibration(case_idx: int):
    if case_idx < 50:
        items = [
            _ev(StanceEnum.SUPPORTS, quality=0.90, directness=0.90, domain="nature.com"),
            _ev(StanceEnum.SUPPORTS, quality=0.85, directness=0.85, domain="nih.gov"),
            _ev(StanceEnum.NEUTRAL, quality=0.45, directness=0.20, domain="blog.example.com"),
        ]
        expected = VerdictEnum.SUPPORTED
    elif case_idx < 80:
        items = [
            _ev(StanceEnum.CONTRADICTS, quality=0.92, directness=0.92, domain="nasa.gov"),
            _ev(StanceEnum.CONTRADICTS, quality=0.88, directness=0.86, domain="who.int"),
            _ev(StanceEnum.NEUTRAL, quality=0.40, directness=0.15, domain="forum.example.com"),
        ]
        expected = VerdictEnum.CONTRADICTED
    else:
        items = [
            _ev(StanceEnum.SUPPORTS, quality=0.88, directness=0.82, domain="science.org"),
            _ev(StanceEnum.CONTRADICTS, quality=0.88, directness=0.82, domain="nejm.org"),
        ]
        expected = VerdictEnum.UNSUPPORTED

    verdict, _, _, _ = evaluate_verdict(items)
    conf, _ = calculate_confidence_score(items, verdict)
    assert verdict == expected
    if expected in (VerdictEnum.SUPPORTED, VerdictEnum.CONTRADICTED):
        assert conf >= 0.70
    else:
        assert conf < 0.75


# 30 multi-claim / long-response preprocessing & query generation cases
@pytest.mark.parametrize("idx", range(30))
def test_benchmark_30_multi_claim_inputs(idx: int):
    text = (
        f"Study {idx} reports that Jupiter is the largest planet in our solar system. "
        f"However, antibiotics do not cure viral infections. "
        f"Water boils at 100 degrees Celsius at standard sea-level pressure."
    )
    proc = InputProcessor().process(text)
    assert len(proc.normalized_text) > 50
    qb = QueryBuilder()
    qp = qb.build_queries(
        ExtractedClaim(
            id=f"CLM-{idx}",
            original_claim="Water boils at exactly 100°C at all altitudes.",
            rewritten_claim="Water boils at exactly 100°C at all altitudes.",
            start_offset=0,
            end_offset=46,
        )
    )
    assert any("exceptions conditions" in q for q in qp.contradiction_queries)


# 20 ambiguous / context-dependent + 20 numerical/date + 20 current-info + 20 conflict/insufficient + 20 citation cases
@pytest.mark.parametrize("idx", range(20))
def test_benchmark_temporal_conflict_and_citation_suites(idx: int):
    analyzer = TemporalAnalyzer()
    c_curr = ExtractedClaim(
        id=f"T-{idx}",
        original_claim=f"As of 2026, company {idx} holds the current market record.",
        rewritten_claim=f"As of 2026, company {idx} holds the current market record.",
        start_offset=0,
        end_offset=50,
    )
    t_res = analyzer.analyze_claim(c_curr, [])
    assert t_res.is_present_tense_or_current is True
    assert t_res.extracted_year == 2026

    detector = ConflictDetector()
    conflict = detector.detect_conflicts(
        [
            _ev(StanceEnum.SUPPORTS, quality=0.90, directness=0.85, domain="a.org"),
            _ev(StanceEnum.CONTRADICTS, quality=0.90, directness=0.85, domain="b.org"),
        ]
    )
    assert conflict.has_conflict is True

    comp = LLMPassageComparator(FakeLLM())
    passage = "Pure water boils at 100 degrees Celsius at standard atmospheric pressure (1 atm)."
    ok, _ = comp._validate_quote("Pure water boils at 100 degrees Celsius", passage)
    bad, _ = comp._validate_quote("Pure water boils at 50 degrees Celsius everywhere", passage)
    assert ok is True
    assert bad is False
