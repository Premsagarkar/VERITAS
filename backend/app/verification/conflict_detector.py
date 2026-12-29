from datetime import datetime
from typing import List, Optional

from backend.app.verification.models import EvidenceItem, StanceEnum
from pydantic import BaseModel, Field


class ConflictAnalysis(BaseModel):
    has_conflict: bool = False
    supporting_count: int = 0
    contradicting_count: int = 0
    stronger_side: str = Field(default="none", description="supports | contradicts | balanced | none")
    supporting_authority_avg: float = 0.0
    contradicting_authority_avg: float = 0.0
    supporting_latest_date: Optional[datetime] = None
    contradicting_latest_date: Optional[datetime] = None
    remaining_uncertainty: float = Field(default=0.0, ge=0.0, le=1.0)
    conflict_summary: str = "No conflict detected among retrieved evidence."


class ConflictDetector:
    def detect_conflicts(
        self,
        evidence_items: List[EvidenceItem],
        quality_threshold: float = 0.55,
        directness_threshold: float = 0.50,
    ) -> ConflictAnalysis:
        # Filter evidence by BOTH quality and directness so tangential/weak snippets don't cause false conflicts
        qualifying = [
            e
            for e in evidence_items
            if e.source_quality >= quality_threshold and e.directness >= directness_threshold
        ]

        supports = [e for e in qualifying if e.stance == StanceEnum.SUPPORTS]
        contradicts = [e for e in qualifying if e.stance == StanceEnum.CONTRADICTS]

        supp_count = len(supports)
        contra_count = len(contradicts)

        supp_weight = sum(e.source_quality * e.directness for e in supports)
        contra_weight = sum(e.source_quality * e.directness for e in contradicts)
        max_w = max(supp_weight, contra_weight)
        min_w = min(supp_weight, contra_weight)

        if supp_count == 0 or contra_count == 0 or (max_w > 0 and min_w < 0.15 * max_w):
            return ConflictAnalysis(
                has_conflict=False,
                supporting_count=supp_count,
                contradicting_count=contra_count,
                stronger_side="supports" if supp_weight > contra_weight else ("contradicts" if contra_weight > supp_weight else "none"),
                supporting_authority_avg=round(sum(e.source_quality for e in supports) / supp_count, 3) if supp_count else 0.0,
                contradicting_authority_avg=round(sum(e.source_quality for e in contradicts) / contra_count, 3) if contra_count else 0.0,
                remaining_uncertainty=0.0,
                conflict_summary="No material conflict detected among direct, high-quality evidence.",
            )

        # Both sides exist with material weight -> Genuine evidentiary conflict
        supp_auth = sum(e.source_quality for e in supports) / supp_count
        contra_auth = sum(e.source_quality for e in contradicts) / contra_count

        # Date tracking
        supp_dates = [e.published_date for e in supports if e.published_date is not None]
        contra_dates = [e.published_date for e in contradicts if e.published_date is not None]

        supp_latest = max(supp_dates) if supp_dates else None
        contra_latest = max(contra_dates) if contra_dates else None

        # Determine stronger side
        weight_diff = supp_weight - contra_weight
        if abs(weight_diff) < 0.25 * (supp_weight + contra_weight):
            stronger = "balanced"
        elif weight_diff > 0:
            stronger = "supports"
        else:
            stronger = "contradicts"

        # Calculate remaining uncertainty (high when weights are close)
        total_w = supp_weight + contra_weight
        min_w = min(supp_weight, contra_weight)
        uncertainty = round(min(1.0, (2.0 * min_w) / (total_w + 1e-5)), 3)

        summary_parts = [
            f"Conflict detected between {supp_count} supporting sources (avg authority {supp_auth:.2f}) "
            f"and {contra_count} contradicting sources (avg authority {contra_auth:.2f})."
        ]

        if stronger == "balanced":
            summary_parts.append("Neither side has a definitive evidentiary advantage.")
        elif stronger == "supports":
            summary_parts.append("Supporting evidence is structurally stronger in authority and directness.")
        else:
            summary_parts.append("Refuting evidence is structurally stronger in authority and directness.")

        if supp_latest and contra_latest:
            if supp_latest > contra_latest:
                summary_parts.append(f"Most recent supporting evidence is newer ({supp_latest.strftime('%Y-%m')}).")
            elif contra_latest > supp_latest:
                summary_parts.append(f"Most recent refuting evidence is newer ({contra_latest.strftime('%Y-%m')}).")

        return ConflictAnalysis(
            has_conflict=True,
            supporting_count=supp_count,
            contradicting_count=contra_count,
            stronger_side=stronger,
            supporting_authority_avg=round(supp_auth, 3),
            contradicting_authority_avg=round(contra_auth, 3),
            supporting_latest_date=supp_latest,
            contradicting_latest_date=contra_latest,
            remaining_uncertainty=uncertainty,
            conflict_summary=" ".join(summary_parts),
        )
