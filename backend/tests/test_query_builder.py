from backend.app.verification.models import ExtractedClaim
from backend.app.verification.query_builder import QueryBuilder


def test_query_builder_generates_support_and_contradiction_queries():
    builder = QueryBuilder()
    claim = ExtractedClaim(
        id="CLM-001",
        original_claim="The James Webb Space Telescope was launched in December 2021.",
        rewritten_claim="The James Webb Space Telescope was launched on December 25, 2021.",
        start_offset=0,
        end_offset=60,
    )

    query_pair = builder.build_queries(claim)

    assert query_pair.claim_id == "CLM-001"
    assert "James Webb Space Telescope" in query_pair.direct_query
    assert len(query_pair.support_queries) >= 2
    assert any("evidence" in q for q in query_pair.support_queries)
    assert len(query_pair.contradiction_queries) >= 2
    assert any("evidence against" in q for q in query_pair.contradiction_queries)
    assert len(query_pair.all_queries) >= 5
