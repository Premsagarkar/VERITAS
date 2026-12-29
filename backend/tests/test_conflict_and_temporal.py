from datetime import datetime, timezone

from backend.app.verification.conflict_detector import ConflictDetector
from backend.app.verification.models import EvidenceItem, ExtractedClaim, StanceEnum
from backend.app.verification.temporal import TemporalAnalyzer


def test_conflict_detector_homogeneous_evidence():
    detector = ConflictDetector()

    items = [
        EvidenceItem(
            id="ev-1",
            claim_id="CLM-001",
            source_quality=0.9,
            directness=0.9,
            passage_text="Evidence text.",
            stance=StanceEnum.SUPPORTS,
        ),
        EvidenceItem(
            id="ev-2",
            claim_id="CLM-001",
            source_quality=0.85,
            directness=0.85,
            passage_text="Evidence text 2.",
            stance=StanceEnum.SUPPORTS,
        ),
    ]

    conflict = detector.detect_conflicts(items)
    assert conflict.has_conflict is False
    assert conflict.supporting_count == 2
    assert conflict.contradicting_count == 0
    assert conflict.remaining_uncertainty == 0.0


def test_conflict_detector_genuine_conflict_with_authority_comparison():
    detector = ConflictDetector()

    items = [
        EvidenceItem(
            id="ev-1",
            claim_id="CLM-001",
            source_quality=0.95,
            directness=0.90,
            passage_text="Supports claim.",
            stance=StanceEnum.SUPPORTS,
            published_date=datetime(2023, 6, 1, tzinfo=timezone.utc),
        ),
        EvidenceItem(
            id="ev-2",
            claim_id="CLM-001",
            source_quality=0.70,
            directness=0.60,
            passage_text="Contradicts claim.",
            stance=StanceEnum.CONTRADICTS,
            published_date=datetime(2021, 1, 1, tzinfo=timezone.utc),
        ),
    ]

    conflict = detector.detect_conflicts(items)
    assert conflict.has_conflict is True
    assert conflict.supporting_count == 1
    assert conflict.contradicting_count == 1
    assert conflict.stronger_side == "supports"
    assert conflict.supporting_authority_avg > conflict.contradicting_authority_avg
    assert conflict.remaining_uncertainty > 0.0
    assert "Conflict detected" in conflict.conflict_summary


def test_temporal_analyzer_explicit_year_and_current_status():
    analyzer = TemporalAnalyzer()

    # Claim with explicit past year
    claim_past = ExtractedClaim(
        id="CLM-001",
        original_claim="The human genome project was completed in 2003.",
        start_offset=0,
        end_offset=46,
    )
    res_past = analyzer.analyze_claim(claim_past, [])
    assert res_past.extracted_year == 2003
    assert res_past.is_present_tense_or_current is False

    # Claim with present-tense marker
    claim_current = ExtractedClaim(
        id="CLM-002",
        original_claim="Satya Nadella is currently the CEO of Microsoft.",
        start_offset=0,
        end_offset=48,
    )
    res_curr = analyzer.analyze_claim(claim_current, [])
    assert res_curr.is_present_tense_or_current is True
    assert "Present Day" in str(res_curr.claim_time_frame)


def test_temporal_analyzer_detects_outdated_assertion():
    analyzer = TemporalAnalyzer()

    claim = ExtractedClaim(
        id="CLM-003",
        original_claim="Jeff Bezos is currently the CEO of Amazon.",
        start_offset=0,
        end_offset=41,
    )

    items = [
        EvidenceItem(
            id="ev-1",
            claim_id="CLM-003",
            source_quality=0.9,
            directness=0.9,
            passage_text="Jeff Bezos leads Amazon as CEO.",
            stance=StanceEnum.SUPPORTS,
            published_date=datetime(2018, 1, 1, tzinfo=timezone.utc),
        ),
        EvidenceItem(
            id="ev-2",
            claim_id="CLM-003",
            source_quality=0.95,
            directness=0.95,
            passage_text="Andy Jassy succeeded Jeff Bezos as CEO of Amazon in 2021.",
            stance=StanceEnum.CONTRADICTS,
            published_date=datetime(2023, 1, 1, tzinfo=timezone.utc),
        ),
    ]

    res = analyzer.analyze_claim(claim, items)
    assert res.is_outdated is True
    assert "Temporal Shift Detected" in str(res.outdated_explanation)
