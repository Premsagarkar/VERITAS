from datetime import datetime, timedelta, timezone
from typing import List, Optional

import pytest
from backend.app.verification.confidence_engine import calculate_confidence_score
from backend.app.verification.models import (
    EvidenceItem,
    StanceEnum,
    VerdictEnum,
)
from backend.app.verification.verdict_engine import (
    calculate_recency_decay,
    evaluate_verdict,
)


def make_evidence(
    stance: StanceEnum,
    quality: float = 0.9,
    directness: float = 0.9,
    days_old: Optional[int] = 0,
    item_id: str = "ev-1",
) -> EvidenceItem:
    pub_date = (
        datetime.now(timezone.utc) - timedelta(days=days_old)
        if days_old is not None
        else None
    )
    return EvidenceItem(
        id=item_id,
        claim_id="CLM-001",
        source_quality=quality,
        directness=directness,
        published_date=pub_date,
        passage_text="Relevant evidence passage excerpt.",
        stance=stance,
    )


# 30+ Comprehensive Parametrized Test Cases
PARAMETRIZED_CASES = [
    # 1. Single high-quality supporting source -> SUPPORTED
    (
        [make_evidence(StanceEnum.SUPPORTS, quality=0.95, directness=0.95, days_old=10)],
        VerdictEnum.SUPPORTED,
        0.55,  # min expected confidence
        "Strong single source support",
    ),
    # 2. Three converging high-quality supporting sources -> SUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.9, directness=0.9, days_old=5, item_id="ev-1"),
            make_evidence(StanceEnum.SUPPORTS, quality=0.85, directness=0.9, days_old=15, item_id="ev-2"),
            make_evidence(StanceEnum.SUPPORTS, quality=0.95, directness=0.85, days_old=30, item_id="ev-3"),
        ],
        VerdictEnum.SUPPORTED,
        0.75,
        "Multiple high-quality supporting sources",
    ),
    # 3. Single high-quality refuting source -> CONTRADICTED
    (
        [make_evidence(StanceEnum.CONTRADICTS, quality=0.95, directness=0.95, days_old=5)],
        VerdictEnum.CONTRADICTED,
        0.55,
        "Strong single source contradiction",
    ),
    # 4. Three converging high-quality refuting sources -> CONTRADICTED
    (
        [
            make_evidence(StanceEnum.CONTRADICTS, quality=0.9, directness=0.9, days_old=10, item_id="ev-1"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.85, directness=0.95, days_old=20, item_id="ev-2"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.95, directness=0.9, days_old=5, item_id="ev-3"),
        ],
        VerdictEnum.CONTRADICTED,
        0.75,
        "Multiple high-quality refuting sources",
    ),
    # 5. Perfect 50/50 tie -> UNSUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.9, directness=0.9, days_old=10, item_id="ev-1"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.9, directness=0.9, days_old=10, item_id="ev-2"),
        ],
        VerdictEnum.UNSUPPORTED,
        0.05,
        "Exact 50/50 tie",
    ),
    # 6. Mixed evidence with insufficient margin (55% support vs 45% contradiction) -> UNSUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.8, directness=0.7, days_old=10, item_id="ev-1"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.7, directness=0.7, days_old=10, item_id="ev-2"),
        ],
        VerdictEnum.UNSUPPORTED,
        0.05,
        "Mixed evidence with narrow margin",
    ),
    # 7. Mixed evidence with strong majority (85% support vs 15% contradiction) -> SUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.95, directness=0.95, days_old=5, item_id="ev-1"),
            make_evidence(StanceEnum.SUPPORTS, quality=0.9, directness=0.9, days_old=10, item_id="ev-2"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.3, directness=0.4, days_old=500, item_id="ev-3"),
        ],
        VerdictEnum.SUPPORTED,
        0.60,
        "Clear majority support despite minor contradiction",
    ),
    # 8. Mixed evidence with strong majority contradiction (85% contradict vs 15% support) -> CONTRADICTED
    (
        [
            make_evidence(StanceEnum.CONTRADICTS, quality=0.95, directness=0.95, days_old=5, item_id="ev-1"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.9, directness=0.9, days_old=10, item_id="ev-2"),
            make_evidence(StanceEnum.SUPPORTS, quality=0.3, directness=0.4, days_old=500, item_id="ev-3"),
        ],
        VerdictEnum.CONTRADICTED,
        0.60,
        "Clear majority contradiction despite minor support",
    ),
    # 9. No evidence retrieved -> UNSUPPORTED
    (
        [],
        VerdictEnum.UNSUPPORTED,
        0.0,
        "Empty evidence list",
    ),
    # 10. Only low-quality sources (insufficient cumulative weight < 0.50) -> UNSUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.2, directness=0.3, days_old=100, item_id="ev-1"),
            make_evidence(StanceEnum.SUPPORTS, quality=0.2, directness=0.2, days_old=100, item_id="ev-2"),
        ],
        VerdictEnum.UNSUPPORTED,
        0.05,
        "Only low-quality evidence below min weight",
    ),
    # 11. Stale evidence from 10 years ago (heavy recency decay) -> UNSUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.8, directness=0.8, days_old=3650, item_id="ev-1"),
        ],
        VerdictEnum.UNSUPPORTED,
        0.05,
        "Stale 10-year old evidence",
    ),
    # 12. Fresh evidence (recent days) overrides stale conflicting evidence -> SUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.95, directness=0.95, days_old=5, item_id="ev-1"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.9, directness=0.9, days_old=3000, item_id="ev-2"),
        ],
        VerdictEnum.SUPPORTED,
        0.50,
        "Recent high quality support beats stale contradiction",
    ),
    # 13. Stale support vs fresh contradiction -> CONTRADICTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.9, directness=0.9, days_old=3000, item_id="ev-1"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.95, directness=0.95, days_old=5, item_id="ev-2"),
        ],
        VerdictEnum.CONTRADICTED,
        0.50,
        "Recent contradiction beats stale support",
    ),
    # 14. Pure neutral evidence -> UNSUPPORTED
    (
        [
            make_evidence(StanceEnum.NEUTRAL, quality=0.9, directness=0.9, days_old=10, item_id="ev-1"),
            make_evidence(StanceEnum.NEUTRAL, quality=0.85, directness=0.85, days_old=20, item_id="ev-2"),
        ],
        VerdictEnum.UNSUPPORTED,
        0.05,
        "All retrieved evidence is neutral",
    ),
    # 15. High quality but very low directness (<0.2) -> UNSUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.9, directness=0.15, days_old=10, item_id="ev-1"),
            make_evidence(StanceEnum.SUPPORTS, quality=0.9, directness=0.10, days_old=10, item_id="ev-2"),
        ],
        VerdictEnum.UNSUPPORTED,
        0.05,
        "Low directness results in weight below threshold",
    ),
    # 16. Moderate directness across many sources accumulating sufficient weight -> SUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.7, directness=0.5, days_old=10, item_id=f"ev-{i}")
            for i in range(4)
        ],
        VerdictEnum.SUPPORTED,
        0.60,
        "Multiple moderate sources accumulating weight",
    ),
    # 17. Moderate directness across many refuting sources -> CONTRADICTED
    (
        [
            make_evidence(StanceEnum.CONTRADICTS, quality=0.7, directness=0.5, days_old=10, item_id=f"ev-{i}")
            for i in range(4)
        ],
        VerdictEnum.CONTRADICTED,
        0.60,
        "Multiple moderate refuting sources accumulating weight",
    ),
    # 18. Undated evidence (uses neutral decay factor 0.85) -> SUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.9, directness=0.9, days_old=None, item_id="ev-1"),
        ],
        VerdictEnum.SUPPORTED,
        0.55,
        "Undated evidence with neutral decay",
    ),
    # 19. Undated contradiction -> CONTRADICTED
    (
        [
            make_evidence(StanceEnum.CONTRADICTS, quality=0.9, directness=0.9, days_old=None, item_id="ev-1"),
        ],
        VerdictEnum.CONTRADICTED,
        0.55,
        "Undated contradiction with neutral decay",
    ),
    # 20. Support score equal to threshold (0.65) with sufficient margin -> SUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.85, directness=0.85, days_old=10, item_id="ev-1"),
            make_evidence(StanceEnum.NEUTRAL, quality=0.5, directness=0.5, days_old=10, item_id="ev-2"),
        ],
        VerdictEnum.SUPPORTED,
        0.45,
        "Support meeting threshold against neutral noise",
    ),
    # 21. Contradiction score equal to threshold (0.65) with sufficient margin -> CONTRADICTED
    (
        [
            make_evidence(StanceEnum.CONTRADICTS, quality=0.85, directness=0.85, days_old=10, item_id="ev-1"),
            make_evidence(StanceEnum.NEUTRAL, quality=0.5, directness=0.5, days_old=10, item_id="ev-2"),
        ],
        VerdictEnum.CONTRADICTED,
        0.45,
        "Contradiction meeting threshold against neutral noise",
    ),
    # 22. Support with 2 high quality + 1 low quality neutral -> SUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.9, directness=0.9, days_old=5, item_id="ev-1"),
            make_evidence(StanceEnum.SUPPORTS, quality=0.9, directness=0.9, days_old=5, item_id="ev-2"),
            make_evidence(StanceEnum.NEUTRAL, quality=0.2, directness=0.3, days_old=50, item_id="ev-3"),
        ],
        VerdictEnum.SUPPORTED,
        0.70,
        "Strong support with minor neutral noise",
    ),
    # 23. Contradiction with 2 high quality + 1 low quality neutral -> CONTRADICTED
    (
        [
            make_evidence(StanceEnum.CONTRADICTS, quality=0.9, directness=0.9, days_old=5, item_id="ev-1"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.9, directness=0.9, days_old=5, item_id="ev-2"),
            make_evidence(StanceEnum.NEUTRAL, quality=0.2, directness=0.3, days_old=50, item_id="ev-3"),
        ],
        VerdictEnum.CONTRADICTED,
        0.70,
        "Strong contradiction with minor neutral noise",
    ),
    # 24. Four supporting sources with varying ages (0d, 100d, 300d, 600d) -> SUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.9, directness=0.9, days_old=0, item_id="ev-1"),
            make_evidence(StanceEnum.SUPPORTS, quality=0.85, directness=0.85, days_old=100, item_id="ev-2"),
            make_evidence(StanceEnum.SUPPORTS, quality=0.8, directness=0.8, days_old=300, item_id="ev-3"),
            make_evidence(StanceEnum.SUPPORTS, quality=0.75, directness=0.75, days_old=600, item_id="ev-4"),
        ],
        VerdictEnum.SUPPORTED,
        0.80,
        "Gradual multi-temporal consensus support",
    ),
    # 25. Four refuting sources with varying ages -> CONTRADICTED
    (
        [
            make_evidence(StanceEnum.CONTRADICTS, quality=0.9, directness=0.9, days_old=0, item_id="ev-1"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.85, directness=0.85, days_old=100, item_id="ev-2"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.8, directness=0.8, days_old=300, item_id="ev-3"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.75, directness=0.75, days_old=600, item_id="ev-4"),
        ],
        VerdictEnum.CONTRADICTED,
        0.80,
        "Gradual multi-temporal consensus contradiction",
    ),
    # 26. Equal quality 3-way split (1 support, 1 contradict, 1 neutral) -> UNSUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.9, directness=0.9, days_old=10, item_id="ev-1"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.9, directness=0.9, days_old=10, item_id="ev-2"),
            make_evidence(StanceEnum.NEUTRAL, quality=0.9, directness=0.9, days_old=10, item_id="ev-3"),
        ],
        VerdictEnum.UNSUPPORTED,
        0.05,
        "Three-way stance split",
    ),
    # 27. High quality support (0.95) with tiny low quality contradiction (0.1) -> SUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.95, directness=0.95, days_old=5, item_id="ev-1"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.1, directness=0.2, days_old=10, item_id="ev-2"),
        ],
        VerdictEnum.SUPPORTED,
        0.55,
        "High quality support dominates negligible contradiction",
    ),
    # 28. High quality contradiction (0.95) with tiny low quality support (0.1) -> CONTRADICTED
    (
        [
            make_evidence(StanceEnum.CONTRADICTS, quality=0.95, directness=0.95, days_old=5, item_id="ev-1"),
            make_evidence(StanceEnum.SUPPORTS, quality=0.1, directness=0.2, days_old=10, item_id="ev-2"),
        ],
        VerdictEnum.CONTRADICTED,
        0.55,
        "High quality contradiction dominates negligible support",
    ),
    # 29. 60% support vs 40% neutral (no contradiction) -> SUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.9, directness=0.9, days_old=10, item_id="ev-1"),
            make_evidence(StanceEnum.NEUTRAL, quality=0.6, directness=0.6, days_old=10, item_id="ev-2"),
        ],
        VerdictEnum.SUPPORTED,
        0.50,
        "Solid support with neutral backdrop and zero contradiction",
    ),
    # 30. 60% contradiction vs 40% neutral (no support) -> CONTRADICTED
    (
        [
            make_evidence(StanceEnum.CONTRADICTS, quality=0.9, directness=0.9, days_old=10, item_id="ev-1"),
            make_evidence(StanceEnum.NEUTRAL, quality=0.6, directness=0.6, days_old=10, item_id="ev-2"),
        ],
        VerdictEnum.CONTRADICTED,
        0.50,
        "Solid contradiction with neutral backdrop and zero support",
    ),
    # 31. Near-boundary support with margin exactly 0.20 -> SUPPORTED
    (
        [
            make_evidence(StanceEnum.SUPPORTS, quality=0.85, directness=0.85, days_old=10, item_id="ev-1"),
            make_evidence(StanceEnum.CONTRADICTS, quality=0.55, directness=0.55, days_old=10, item_id="ev-2"),
        ],
        VerdictEnum.SUPPORTED,
        0.30,
        "Support satisfying exact decision margin",
    ),
    # 32. Near-boundary contradiction with margin exactly 0.20 -> CONTRADICTED
    (
        [
            make_evidence(StanceEnum.CONTRADICTS, quality=0.85, directness=0.85, days_old=10, item_id="ev-1"),
            make_evidence(StanceEnum.SUPPORTS, quality=0.55, directness=0.55, days_old=10, item_id="ev-2"),
        ],
        VerdictEnum.CONTRADICTED,
        0.30,
        "Contradiction satisfying exact decision margin",
    ),
]


@pytest.mark.parametrize("items,expected_verdict,min_confidence,scenario_name", PARAMETRIZED_CASES)
def test_parametrized_verdict_and_confidence(
    items: List[EvidenceItem],
    expected_verdict: VerdictEnum,
    min_confidence: float,
    scenario_name: str,
):
    verdict, support_s, contradict_s, reason = evaluate_verdict(items)
    conf_score, breakdown = calculate_confidence_score(items, verdict)

    assert verdict == expected_verdict, f"Failed for scenario: {scenario_name}. Reason: {reason}"
    assert conf_score >= min_confidence, f"Confidence {conf_score} below expected {min_confidence} for {scenario_name}"

    # Breakdown invariants
    assert 0.0 <= breakdown.evidence_strength <= 1.0
    assert 0.0 <= breakdown.source_authority <= 1.0
    assert 0.0 <= breakdown.consensus_agreement <= 1.0
    assert 0.0 <= breakdown.directness <= 1.0
    assert 0.0 <= breakdown.recency <= 1.0
    assert 0.0 <= breakdown.conflict_penalty <= 1.0
    assert 0.0 <= breakdown.final_score <= 1.0


def test_recency_decay_mathematical_properties():
    now = datetime.now(timezone.utc)

    # 0 days -> decay is 1.0
    assert calculate_recency_decay(now, reference_date=now) == 1.0

    # 730 days (1 half life) -> decay is 0.5
    half_life_date = now - timedelta(days=730)
    assert pytest.approx(calculate_recency_decay(half_life_date, reference_date=now), abs=0.01) == 0.5

    # 1460 days (2 half lives) -> decay is 0.25
    two_half_lives = now - timedelta(days=1460)
    assert pytest.approx(calculate_recency_decay(two_half_lives, reference_date=now), abs=0.01) == 0.25
