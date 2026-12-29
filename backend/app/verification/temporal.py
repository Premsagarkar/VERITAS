import re
from datetime import datetime, timezone
from typing import List, Optional

from backend.app.verification.models import EvidenceItem, ExtractedClaim, StanceEnum
from pydantic import BaseModel


class TemporalAnalysis(BaseModel):
    extracted_year: Optional[int] = None
    is_present_tense_or_current: bool = False
    claim_time_frame: Optional[str] = None
    is_outdated: bool = False
    outdated_explanation: Optional[str] = None


class TemporalAnalyzer:
    CURRENT_MARKERS = [
        r"\bcurrently\b",
        r"\bas of\b",
        r"\bat present\b",
        r"\bnow\b",
        r"\btoday\b",
        r"\blatest\b",
        r"\bholds the record\b",
        r"\bis the current\b",
        r"\bis the ceo\b",
        r"\bis the president\b",
    ]

    def analyze_claim(
        self,
        claim: ExtractedClaim,
        evidence_items: List[EvidenceItem],
        reference_date: Optional[datetime] = None,
    ) -> TemporalAnalysis:
        text = (claim.rewritten_claim or claim.original_claim).lower()
        now = reference_date or datetime.now(timezone.utc)
        current_year = now.year

        # 1. Extract explicit year mentions (e.g. 1900-2099)
        year_matches = re.findall(r"\b(19\d\d|20\d\d)\b", text)
        extracted_year = int(year_matches[0]) if year_matches else None

        # 2. Check for present-tense / current status markers
        is_current = any(re.search(pat, text) for pat in self.CURRENT_MARKERS)

        time_frame = None
        if extracted_year:
            time_frame = f"Year {extracted_year}"
        elif is_current:
            time_frame = f"Present Day (circa {current_year})"

        # 3. Detect "was true then, outdated now"
        # Condition: Claim makes a current assertion, but older evidence supports while newer evidence refutes
        is_outdated = False
        outdated_explanation = None

        if is_current and evidence_items:
            supports = [e for e in evidence_items if e.stance == StanceEnum.SUPPORTS and e.published_date]
            contradicts = [e for e in evidence_items if e.stance == StanceEnum.CONTRADICTS and e.published_date]

            if supports and contradicts:
                oldest_support_year = min(e.published_date.year for e in supports)
                newest_contradict_year = max(e.published_date.year for e in contradicts)

                if newest_contradict_year > oldest_support_year + 1:
                    is_outdated = True
                    outdated_explanation = (
                        f"Temporal Shift Detected: Assertion may have been true circa {oldest_support_year}, "
                        f"but more recent authoritative evidence from {newest_contradict_year} indicates it is now outdated or superseded."
                    )
        elif extracted_year and extracted_year < current_year - 5 and is_current:
            is_outdated = True
            outdated_explanation = (
                f"Historical Timestamp: Claim references {extracted_year} but frames it as current status."
            )

        return TemporalAnalysis(
            extracted_year=extracted_year,
            is_present_tense_or_current=is_current,
            claim_time_frame=time_frame,
            is_outdated=is_outdated,
            outdated_explanation=outdated_explanation,
        )
