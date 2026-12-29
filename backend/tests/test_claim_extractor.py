import json

import pytest
from backend.app.verification.claim_extractor import LLMClaimExtractor
from backend.app.verification.llm.fake_llm import FakeLLM


@pytest.mark.asyncio
async def test_claim_extractor_with_fake_llm():
    sample_json = json.dumps({
        "claims": [
            {
                "claim": "Water boils at 100 degrees Celsius at 1 atmosphere of pressure.",
                "original_span": "Water boils at 100°C at 1 atm.",
                "category": "scientific",
                "checkable": True,
            },
            {
                "claim": "The boiling point of water decreases at higher altitudes.",
                "original_span": "Its boiling point decreases at higher altitudes.",
                "category": "scientific",
                "checkable": True,
            },
        ]
    })

    fake_llm = FakeLLM(default_response=sample_json)
    extractor = LLMClaimExtractor(fake_llm)

    text = "Water boils at 100°C at 1 atm. Its boiling point decreases at higher altitudes."
    claims = await extractor.extract_claims(text)

    assert len(claims) == 2
    assert claims[0].id == "CLM-001"
    assert claims[0].original_claim == "Water boils at 100 degrees Celsius at 1 atmosphere of pressure."
    assert claims[0].start_offset == 0
    assert claims[0].end_offset == len("Water boils at 100°C at 1 atm.")
    assert claims[1].id == "CLM-002"


@pytest.mark.asyncio
async def test_claim_extractor_rule_based_fallback_on_llm_failure():
    fake_llm = FakeLLM(should_fail=True)
    extractor = LLMClaimExtractor(fake_llm)

    text = "Albert Einstein won the Nobel Prize in Physics in 1921. He received it for his explanation of the photoelectric effect. Hello, hope this helps!"
    claims = await extractor.extract_claims(text)

    # Should filter out "Hello, hope this helps!" greeting and extract the 2 factual sentences
    assert len(claims) == 2
    assert claims[0].id == "CLM-001"
    assert "Albert Einstein" in claims[0].original_claim
    assert claims[1].id == "CLM-002"
    assert "photoelectric effect" in claims[1].original_claim


@pytest.mark.asyncio
async def test_claim_extractor_markdown_json_cleaning():
    markdown_json = "```json\n" + json.dumps({
        "claims": [
            {
                "claim": "The speed of light in vacuum is approximately 299,792 kilometers per second.",
                "original_span": "The speed of light is 299,792 km/s.",
                "category": "scientific",
                "checkable": True,
            }
        ]
    }) + "\n```"

    fake_llm = FakeLLM(default_response=markdown_json)
    extractor = LLMClaimExtractor(fake_llm)

    text = "The speed of light is 299,792 km/s."
    claims = await extractor.extract_claims(text)

    assert len(claims) == 1
    assert claims[0].id == "CLM-001"
    assert "299,792" in claims[0].original_claim


@pytest.mark.asyncio
async def test_claim_extractor_returns_empty_for_topic_phrase():
    fake_llm = FakeLLM(default_response='{"claims": []}')
    extractor = LLMClaimExtractor(fake_llm)

    claims = await extractor.extract_claims("Pacific Ocean and Vitamin C")
    assert claims == []


@pytest.mark.asyncio
async def test_claim_extractor_fallback_skips_bare_topic_phrase():
    fake_llm = FakeLLM(should_fail=True)
    extractor = LLMClaimExtractor(fake_llm)

    assert await extractor.extract_claims("Pacific Ocean and Vitamin C") == []
    normal = await extractor.extract_claims("Water boils at 100 degrees Celsius at sea level.")
    assert len(normal) == 1
