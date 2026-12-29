import math
from datetime import datetime
from typing import List, Optional, Tuple

from backend.app.verification.models import (
    ConfidenceBreakdown,
    EvidenceItem,
    StanceEnum,
    VerdictEnum,
)
from backend.app.verification.verdict_engine import (
    calculate_recency_decay,
    compute_evidence_weights,
)

# Component Weights for Confidence Score Calculation
WEIGHT_EVIDENCE_STRENGTH = 0.30
WEIGHT_SOURCE_AUTHORITY = 0.25
WEIGHT_CONSENSUS_AGREEMENT = 0.20
WEIGHT_DIRECTNESS = 0.15
WEIGHT_RECENCY = 0.10


def calculate_confidence_score(
    evidence_items: List[EvidenceItem],
    verdict: VerdictEnum,
    reference_date: Optional[datetime] = None,
) -> Tuple[float, ConfidenceBreakdown]:
    """
    Pure deterministic confidence score computation engine (NO LLM).

    Combines:
    - Evidence strength (cumulative weight saturation) (30%)
    - Source authority (average quality of agreeing sources) (25%)
    - Consensus agreement (ratio of dominant stance to total) (20%)
    - Directness (how directly passages address the claim) (15%)
    - Recency (publication date freshness factor) (10%)
    - Conflict penalty deduction (attenuates confidence when evidence conflicts)

    Returns: (final_confidence_float, ConfidenceBreakdown)
    """
    if not evidence_items:
        breakdown = ConfidenceBreakdown(
            evidence_strength=0.0,
            source_authority=0.0,
            consensus_agreement=0.0,
            directness=0.0,
            recency=0.0,
            conflict_penalty=0.0,
            final_score=0.0,
        )
        return 0.0, breakdown

    weighted_items = compute_evidence_weights(
        evidence_items,
        reference_date=reference_date,
    )
    total_weight = sum(w for _, w in weighted_items)

    if total_weight <= 0.0:
        breakdown = ConfidenceBreakdown(
            evidence_strength=0.0,
            source_authority=0.0,
            consensus_agreement=0.0,
            directness=0.0,
            recency=0.0,
            conflict_penalty=0.0,
            final_score=0.0,
        )
        return 0.0, breakdown

    # 1. Evidence Strength: Non-linear saturation curve (reaches ~0.86 at W=3.0)
    evidence_strength = min(1.0, 1.0 - math.exp(-total_weight / 1.5))

    # Relevant items matching assigned verdict stance (or all items if unsupported)
    target_stance = (
        StanceEnum.SUPPORTS
        if verdict == VerdictEnum.SUPPORTED
        else (StanceEnum.CONTRADICTS if verdict == VerdictEnum.CONTRADICTED else None)
    )

    if target_stance:
        relevant = [(item, w) for item, w in weighted_items if item.stance == target_stance]
    else:
        relevant = weighted_items

    rel_weight_sum = sum(w for _, w in relevant) if relevant else 0.0

    # 2. Source Authority: Weighted average source quality
    if rel_weight_sum > 0.0:
        source_authority = sum(item.source_quality * w for item, w in relevant) / rel_weight_sum
        directness = sum(item.directness * w for item, w in relevant) / rel_weight_sum
        recency = sum(
            calculate_recency_decay(item.published_date, reference_date=reference_date) * w
            for item, w in relevant
        ) / rel_weight_sum
    else:
        source_authority = sum(item.source_quality for item in evidence_items) / len(evidence_items)
        directness = sum(item.directness for item in evidence_items) / len(evidence_items)
        recency = sum(
            calculate_recency_decay(item.published_date, reference_date=reference_date)
            for item in evidence_items
        ) / len(evidence_items)

    # 3. Consensus Agreement & Conflict Penalty
    support_w = sum(w for item, w in weighted_items if item.stance == StanceEnum.SUPPORTS)
    contradict_w = sum(w for item, w in weighted_items if item.stance == StanceEnum.CONTRADICTS)

    consensus_agreement = max(support_w, contradict_w) / total_weight
    minority_weight = min(support_w, contradict_w)
    conflict_penalty = min(1.0, (2.0 * minority_weight) / total_weight)

    # Compute Weighted Base Score
    base_score = (
        WEIGHT_EVIDENCE_STRENGTH * evidence_strength
        + WEIGHT_SOURCE_AUTHORITY * source_authority
        + WEIGHT_CONSENSUS_AGREEMENT * consensus_agreement
        + WEIGHT_DIRECTNESS * directness
        + WEIGHT_RECENCY * recency
    )

    # Apply conflict attenuation
    attenuated_score = base_score * (1.0 - 0.45 * conflict_penalty)

    # Weak-source ceiling: prevent low-authority web/forum sources from inflating confidence
    if verdict in (VerdictEnum.SUPPORTED, VerdictEnum.CONTRADICTED) and relevant:
        max_rel_auth = max(item.source_quality for item, _ in relevant)
        if max_rel_auth < 0.55:
            attenuated_score = min(attenuated_score, 0.62)
    elif verdict == VerdictEnum.UNSUPPORTED:
        attenuated_score = min(attenuated_score, 0.45)

    # Floor / Ceiling capping
    final_score = round(max(0.05, min(0.99, attenuated_score)), 4)

    breakdown = ConfidenceBreakdown(
        evidence_strength=round(evidence_strength, 4),
        source_authority=round(source_authority, 4),
        consensus_agreement=round(consensus_agreement, 4),
        directness=round(directness, 4),
        recency=round(recency, 4),
        conflict_penalty=round(conflict_penalty, 4),
        final_score=final_score,
    )

    return final_score, breakdown
