import math
from datetime import datetime, timezone
from typing import List, Optional, Tuple

from backend.app.verification.models import (
    EvidenceItem,
    StanceEnum,
    VerdictEnum,
)

# Default verdict thresholds
DEFAULT_SUPPORT_THRESHOLD = 0.65
DEFAULT_CONTRADICTION_THRESHOLD = 0.65
DEFAULT_DECISION_MARGIN = 0.20
DEFAULT_MIN_TOTAL_WEIGHT = 0.50
DEFAULT_RECENCY_HALF_LIFE_DAYS = 730.0  # 2 years


def calculate_recency_decay(
    published_date: Optional[datetime],
    reference_date: Optional[datetime] = None,
    half_life_days: float = DEFAULT_RECENCY_HALF_LIFE_DAYS,
) -> float:
    """
    Computes exponential recency decay factor in [0.0, 1.0].
    decay = 2^(-delta_days / half_life)
    If no date is present, assumes neutral decay factor of 0.85.
    """
    if published_date is None:
        return 0.85

    ref = reference_date or datetime.now(timezone.utc)
    # Ensure timezone awareness match
    if published_date.tzinfo is None:
        published_date = published_date.replace(tzinfo=timezone.utc)
    if ref.tzinfo is None:
        ref = ref.replace(tzinfo=timezone.utc)

    delta_days = max(0.0, (ref - published_date).total_seconds() / 86400.0)
    decay = math.pow(0.5, delta_days / half_life_days)
    return max(0.1, min(1.0, decay))


def compute_evidence_weights(
    evidence_items: List[EvidenceItem],
    reference_date: Optional[datetime] = None,
    half_life_days: float = DEFAULT_RECENCY_HALF_LIFE_DAYS,
) -> List[Tuple[EvidenceItem, float]]:
    """
    Calculates the effective weight of each evidence item based on:
    weight = source_quality * directness * recency_decay
    """
    weighted_items: List[Tuple[EvidenceItem, float]] = []
    for item in evidence_items:
        recency = calculate_recency_decay(
            item.published_date,
            reference_date=reference_date,
            half_life_days=half_life_days,
        )
        weight = item.source_quality * item.directness * recency
        weighted_items.append((item, max(0.0, weight)))
    return weighted_items


def compute_verdict_scores(
    evidence_items: List[EvidenceItem],
    reference_date: Optional[datetime] = None,
    half_life_days: float = DEFAULT_RECENCY_HALF_LIFE_DAYS,
    min_total_weight: float = DEFAULT_MIN_TOTAL_WEIGHT,
) -> Tuple[float, float, float]:
    """
    Computes normalized and effective support score S and contradiction score C.
    Returns: (support_score, contradiction_score, total_weight)
    """
    if not evidence_items:
        return 0.0, 0.0, 0.0

    weighted_items = compute_evidence_weights(
        evidence_items,
        reference_date=reference_date,
        half_life_days=half_life_days,
    )

    # Exclude irrelevant/low-directness NEUTRAL items from diluting directional scores
    relevant_items = [
        (item, w)
        for item, w in weighted_items
        if item.stance != StanceEnum.NEUTRAL or item.directness >= 0.45
    ]
    if not relevant_items:
        relevant_items = weighted_items

    total_weight = sum(w for _, w in relevant_items)
    if total_weight <= 0.0:
        return 0.0, 0.0, 0.0

    support_sum = sum(w for item, w in relevant_items if item.stance == StanceEnum.SUPPORTS)
    contradict_sum = sum(w for item, w in relevant_items if item.stance == StanceEnum.CONTRADICTS)

    raw_support = support_sum / total_weight
    raw_contradict = contradict_sum / total_weight

    # Scale by total weight sufficiency
    sufficiency_factor = min(1.0, total_weight / min_total_weight)
    effective_support = raw_support * sufficiency_factor
    effective_contradict = raw_contradict * sufficiency_factor

    return (
        round(effective_support, 4),
        round(effective_contradict, 4),
        round(total_weight, 4),
    )


def evaluate_verdict(
    evidence_items: List[EvidenceItem],
    support_threshold: float = DEFAULT_SUPPORT_THRESHOLD,
    contradiction_threshold: float = DEFAULT_CONTRADICTION_THRESHOLD,
    margin: float = DEFAULT_DECISION_MARGIN,
    min_total_weight: float = DEFAULT_MIN_TOTAL_WEIGHT,
    reference_date: Optional[datetime] = None,
) -> Tuple[VerdictEnum, float, float, str]:
    """
    Pure deterministic verdict evaluation engine (NO LLM).

    Rules:
    1. If evidence is empty or total weight < min_total_weight -> UNSUPPORTED.
    2. If S >= T_s and (S - C) >= margin -> SUPPORTED.
    3. If C >= T_c and (C - S) >= margin -> CONTRADICTED.
    4. In all other cases (ties, mixed evidence, weak evidence) -> UNSUPPORTED.

    Returns: (VerdictEnum, support_score, contradiction_score, reason)
    """
    if not evidence_items:
        return (
            VerdictEnum.UNSUPPORTED,
            0.0,
            0.0,
            "No evidence retrieved to verify this claim.",
        )

    support_score, contradict_score, total_weight = compute_verdict_scores(
        evidence_items,
        reference_date=reference_date,
        min_total_weight=min_total_weight,
    )

    if total_weight < min_total_weight:
        return (
            VerdictEnum.UNSUPPORTED,
            support_score,
            contradict_score,
            f"Evidence weight ({total_weight:.2f}) is below minimum reliability threshold ({min_total_weight:.2f}).",
        )

    score_diff = support_score - contradict_score

    # Check SUPPORTED rule
    if support_score >= support_threshold and score_diff >= margin:
        return (
            VerdictEnum.SUPPORTED,
            support_score,
            contradict_score,
            f"Corroborated by high-quality evidence (support score: {support_score:.2f}, margin: {score_diff:.2f}).",
        )

    # Check CONTRADICTED rule
    if contradict_score >= contradiction_threshold and (-score_diff) >= margin:
        return (
            VerdictEnum.CONTRADICTED,
            support_score,
            contradict_score,
            f"Refuted by high-quality evidence (contradiction score: {contradict_score:.2f}, margin: {-score_diff:.2f}).",
        )

    # Inconclusive / Mixed / Insufficient margin
    if support_score > 0.3 and contradict_score > 0.3:
        reason = f"Mixed/conflicting evidence detected (support: {support_score:.2f}, contradiction: {contradict_score:.2f})."
    else:
        reason = f"Evidence is inconclusive or below decision thresholds (support: {support_score:.2f}, contradiction: {contradict_score:.2f})."

    return (
        VerdictEnum.UNSUPPORTED,
        support_score,
        contradict_score,
        reason,
    )
