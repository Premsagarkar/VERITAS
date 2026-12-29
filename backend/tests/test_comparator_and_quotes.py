import json

import pytest
from backend.app.verification.comparator import LLMPassageComparator
from backend.app.verification.llm.fake_llm import FakeLLM
from backend.app.verification.models import ExtractedClaim, StanceEnum
from backend.app.verification.retrieval.models import Passage


@pytest.mark.asyncio
async def test_comparator_valid_verbatim_quote():
    passage_text = "The James Webb Space Telescope was successfully launched from Kourou on December 25, 2021 aboard an Ariane 5 rocket."
    passage = Passage(
        source_name="ESA",
        title="JWST Launch",
        url="https://esa.int/jwst",
        text_passage=passage_text,
        provider="web",
    )

    claim = ExtractedClaim(
        id="CLM-001",
        original_claim="The James Webb Telescope was launched in December 2021.",
        start_offset=0,
        end_offset=50,
    )

    llm_payload = json.dumps({
        "stance": "supports",
        "quote": "successfully launched from Kourou on December 25, 2021",
        "explanation": "Directly confirms the launch date of December 25, 2021.",
    })

    fake_llm = FakeLLM(default_response=llm_payload)
    comparator = LLMPassageComparator(fake_llm)

    res = await comparator.compare(claim, passage)

    assert res.stance == StanceEnum.SUPPORTS
    assert res.quote_valid is True
    assert res.verbatim_quote == "successfully launched from Kourou on December 25, 2021"


@pytest.mark.asyncio
async def test_comparator_rejects_hallucinated_quote_and_demotes_to_neutral():
    passage_text = "Global sea levels rose by approximately 20 centimeters over the past century."
    passage = Passage(
        source_name="IPCC",
        title="Sea Level Report",
        url="https://ipcc.ch/report",
        text_passage=passage_text,
        provider="web",
    )

    claim = ExtractedClaim(
        id="CLM-002",
        original_claim="Sea levels rose 20cm.",
        start_offset=0,
        end_offset=20,
    )

    # LLM hallucinates words not in the passage
    llm_payload = json.dumps({
        "stance": "supports",
        "quote": "Oceanic water levels have dramatically increased by 20 centimeters across the globe.",
        "explanation": "Supports the claim.",
    })

    fake_llm = FakeLLM(default_response=llm_payload)
    comparator = LLMPassageComparator(fake_llm)

    res = await comparator.compare(claim, passage)

    # Must be demoted to NEUTRAL because quote is hallucinated/not found in passage
    assert res.stance == StanceEnum.NEUTRAL
    assert res.quote_valid is False
    assert "[Quote Verification Failed]" in res.explanation
