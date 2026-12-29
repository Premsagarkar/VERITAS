import json

import pytest
from backend.app.verification.entity_resolver import EntityResolver
from backend.app.verification.llm.fake_llm import FakeLLM
from backend.app.verification.models import ExtractedClaim


@pytest.mark.asyncio
async def test_entity_resolver_with_fake_llm():
    sample_response = json.dumps({
        "rewritten_claim": "The James Webb Space Telescope was launched on December 25, 2021.",
        "resolved_entities": [
            {
                "term": "It",
                "resolved_to": "The James Webb Space Telescope",
            }
        ],
        "resolution_notes": "Resolved 'It' to 'The James Webb Space Telescope' from context",
    })

    fake_llm = FakeLLM(default_response=sample_response)
    resolver = EntityResolver(fake_llm)

    claim = ExtractedClaim(
        id="CLM-001",
        original_claim="It was launched on December 25, 2021.",
        start_offset=45,
        end_offset=85,
    )
    context = "NASA developed the James Webb Space Telescope. It was launched on December 25, 2021."

    res = await resolver.resolve_claim(claim, context)

    assert res.claim_id == "CLM-001"
    assert res.original_claim == "It was launched on December 25, 2021."
    assert res.rewritten_claim == "The James Webb Space Telescope was launched on December 25, 2021."
    assert len(res.resolved_entities) == 1
    assert "James Webb" in res.resolution_notes


@pytest.mark.asyncio
async def test_entity_resolver_fallback_on_llm_failure():
    fake_llm = FakeLLM(should_fail=True)
    resolver = EntityResolver(fake_llm)

    claim = ExtractedClaim(
        id="CLM-002",
        original_claim="The company reported record quarterly revenue.",
        start_offset=0,
        end_offset=46,
    )
    context = "Apple held its earnings call yesterday. The company reported record quarterly revenue."

    res = await resolver.resolve_claim(claim, context)
    assert res.rewritten_claim == "The company reported record quarterly revenue."
    assert "Fallback" in res.resolution_notes
