import json
from types import SimpleNamespace
from unittest.mock import AsyncMock, patch

import httpx
import openai
import pytest
from backend.app.verification.llm.anthropic_provider import AnthropicProvider
from backend.app.verification.llm.base import LLMMessage
from backend.app.verification.llm.factory import (
    DEFAULT_GEMINI_MODEL,
    GEMINI_OPENAI_BASE_URL,
    get_llm_provider,
)
from backend.app.verification.llm.fake_llm import FakeLLM
from backend.app.verification.llm.openai_provider import OpenAIProvider


@pytest.mark.asyncio
async def test_anthropic_provider_sdk_call_no_temperature_kwarg():
    """Exercises real AnthropicProvider.generate() with SDK messages.create mocked."""
    provider = AnthropicProvider(api_key="test-anthropic-key", model="claude-3-5-sonnet-20241022")

    mock_response = SimpleNamespace(
        content=[SimpleNamespace(text='{"claims": []}')],
        usage=SimpleNamespace(input_tokens=15, output_tokens=8),
    )
    mock_create = AsyncMock(return_value=mock_response)
    mock_client = SimpleNamespace(messages=SimpleNamespace(create=mock_create))
    provider._client = mock_client

    res = await provider.generate(
        messages=[
            LLMMessage(role="system", content="You are a fact checker."),
            LLMMessage(role="user", content="Water boils at 100C."),
        ],
        temperature=0.0,
        max_tokens=512,
        json_mode=True,
    )

    mock_create.assert_awaited_once()
    call_kwargs = mock_create.call_args.kwargs
    assert "temperature" not in call_kwargs
    assert call_kwargs["model"] == "claude-3-5-sonnet-20241022"
    assert call_kwargs["max_tokens"] == 512
    assert "Output ONLY valid JSON" in call_kwargs["system"]
    assert call_kwargs["messages"] == [{"role": "user", "content": "Water boils at 100C."}]

    assert res.content == '{"claims": []}'
    assert res.prompt_tokens == 15
    assert res.completion_tokens == 8
    assert res.total_tokens == 23
    assert res.model == "claude-3-5-sonnet-20241022"


@pytest.mark.asyncio
async def test_openai_provider_sdk_call_json_mode():
    """Exercises real OpenAIProvider.generate() with SDK chat.completions.create mocked."""
    provider = OpenAIProvider(api_key="test-openai-key", model="gpt-4o-mini")

    mock_response = SimpleNamespace(
        choices=[SimpleNamespace(message=SimpleNamespace(content='{"claims": ["Water boils at 100C"]}'))],
        usage=SimpleNamespace(prompt_tokens=20, completion_tokens=12),
    )
    mock_create = AsyncMock(return_value=mock_response)
    mock_client = SimpleNamespace(chat=SimpleNamespace(completions=SimpleNamespace(create=mock_create)))
    provider._client = mock_client

    res = await provider.generate(
        messages=[LLMMessage(role="user", content="Extract claims")],
        temperature=0.0,
        max_tokens=256,
        json_mode=True,
    )

    mock_create.assert_awaited_once()
    call_kwargs = mock_create.call_args.kwargs
    assert call_kwargs["model"] == "gpt-4o-mini"
    assert call_kwargs["max_tokens"] == 256
    assert call_kwargs["temperature"] == 0.0
    assert call_kwargs["response_format"] == {"type": "json_object"}
    assert "json" in call_kwargs["messages"][0]["content"].lower()

    assert res.content == '{"claims": ["Water boils at 100C"]}'
    assert res.total_tokens == 32
    assert res.model == "gpt-4o-mini"


def test_factory_selects_configured_provider(monkeypatch):
    """Verifies get_llm_provider() routes to OpenAIProvider or AnthropicProvider when not testing."""
    with patch("backend.app.verification.llm.factory.settings") as mock_settings:
        mock_settings.is_testing = False
        mock_settings.LLM_PROVIDER = "openai"
        mock_settings.OPENAI_API_KEY = "sk-test"
        mock_settings.ANTHROPIC_API_KEY = ""
        monkeypatch.setenv("LLM_PROVIDER", "openai")
        assert isinstance(get_llm_provider(), OpenAIProvider)

        mock_settings.LLM_PROVIDER = "anthropic"
        mock_settings.OPENAI_API_KEY = ""
        mock_settings.ANTHROPIC_API_KEY = "sk-ant-test"
        monkeypatch.setenv("LLM_PROVIDER", "anthropic")
        assert isinstance(get_llm_provider(), AnthropicProvider)

        mock_settings.LLM_PROVIDER = "mock"
        monkeypatch.setenv("LLM_PROVIDER", "mock")
        assert isinstance(get_llm_provider(), FakeLLM)


@pytest.mark.asyncio
async def test_gemini_provider_reuses_openai_with_base_url_and_strips_fences():
    """Verifies Gemini OpenAI-compatible provider sets base_url, model, and strips markdown JSON fences."""
    provider = OpenAIProvider(
        api_key="test-gemini-key",
        model=DEFAULT_GEMINI_MODEL,
        base_url=GEMINI_OPENAI_BASE_URL,
    )

    assert str(provider.client.base_url).rstrip("/") == GEMINI_OPENAI_BASE_URL.rstrip("/")

    mock_response = SimpleNamespace(
        choices=[SimpleNamespace(message=SimpleNamespace(content='```json\n{"claims": ["Water boils at 100C"]}\n```'))],
        usage=SimpleNamespace(prompt_tokens=18, completion_tokens=10),
    )
    mock_create = AsyncMock(return_value=mock_response)
    provider._client = SimpleNamespace(chat=SimpleNamespace(completions=SimpleNamespace(create=mock_create)))

    res = await provider.generate(
        messages=[LLMMessage(role="user", content="Extract claims")],
        json_mode=True,
    )

    assert res.content == '{"claims": ["Water boils at 100C"]}'
    assert res.model == DEFAULT_GEMINI_MODEL


@pytest.mark.asyncio
async def test_openai_provider_retries_on_429_rate_limit(monkeypatch):
    """Verifies HTTP 429 triggers exponential backoff retries and raises RuntimeError if exhausted."""
    sleep_calls = []

    async def fake_sleep(seconds):
        sleep_calls.append(seconds)

    monkeypatch.setattr("backend.app.verification.llm.openai_provider.asyncio.sleep", fake_sleep)

    req = httpx.Request("POST", "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions")
    resp = httpx.Response(429, request=req)
    rate_err = openai.RateLimitError("Rate limit exceeded", response=resp, body=None)

    mock_create = AsyncMock(side_effect=rate_err)
    provider = OpenAIProvider(
        api_key="test-gemini-key",
        model=DEFAULT_GEMINI_MODEL,
        base_url=GEMINI_OPENAI_BASE_URL,
        max_retries=3,
        min_interval_seconds=0.0,
    )
    provider._client = SimpleNamespace(chat=SimpleNamespace(completions=SimpleNamespace(create=mock_create)))

    with pytest.raises(RuntimeError, match="OpenAI completion failed"):
        await provider.generate([LLMMessage(role="user", content="Hi")])

    assert mock_create.await_count == 3
    assert sleep_calls == [5.0, 10.0]


@pytest.mark.asyncio
async def test_openai_provider_429_then_success_honours_retry_delay(monkeypatch):
    """Mocks SDK to return HTTP 429 with Gemini retryDelay on attempt 1, then succeed on attempt 2."""
    sleep_calls = []

    async def fake_sleep(seconds):
        sleep_calls.append(seconds)

    monkeypatch.setattr("backend.app.verification.llm.openai_provider.asyncio.sleep", fake_sleep)

    req = httpx.Request("POST", "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions")
    resp = httpx.Response(429, request=req)
    rate_err = openai.RateLimitError(
        "Quota exceeded. Please retry in 12.0s. retryDelay: '12s'",
        response=resp,
        body=None,
    )
    ok_resp = SimpleNamespace(
        choices=[SimpleNamespace(message=SimpleNamespace(content="OK"))],
        usage=SimpleNamespace(prompt_tokens=5, completion_tokens=2),
    )

    mock_create = AsyncMock(side_effect=[rate_err, ok_resp])
    provider = OpenAIProvider(
        api_key="test-gemini-key",
        model=DEFAULT_GEMINI_MODEL,
        base_url=GEMINI_OPENAI_BASE_URL,
        min_interval_seconds=0.0,
    )
    provider._client = SimpleNamespace(chat=SimpleNamespace(completions=SimpleNamespace(create=mock_create)))

    res = await provider.generate([LLMMessage(role="user", content="Reply OK")])
    assert res.content == "OK"
    assert mock_create.await_count == 2
    assert sleep_calls == [13.5]


@pytest.mark.asyncio
async def test_pipeline_marks_rate_limited_claim_and_excludes_from_counters():
    """Ensures a 429-failed claim is marked RATE_LIMITED and excluded from supported/contradicted/unsupported."""
    from backend.app.verification.models import VerdictEnum
    from backend.app.verification.pipeline import VerificationPipeline
    from backend.app.verification.retrieval.models import Passage
    from backend.app.verification.retrieval.orchestrator import RetrievalOrchestrator

    class _Provider:
        provider_name = "mock"

        async def search(self, query: str, limit: int = 5):
            return [
                Passage(
                    source_name="Wiki",
                    title="Boiling",
                    url="https://en.wikipedia.org/wiki/Boiling",
                    text_passage="Water boils at 100 degrees Celsius at sea level under standard atmospheric pressure.",
                    provider="mock",
                )
            ]

    class _RateLimitedLLM:
        def __init__(self):
            self.calls = 0

        async def generate(self, messages, **kwargs):
            self.calls += 1
            if self.calls == 1:
                return SimpleNamespace(
                    content='{"claims":[{"claim":"Water boils at 100C.","original_span":"Water boils at 100C."}]}'
                )
            raise RuntimeError("OpenAI completion failed: Error code: 429 - RESOURCE_EXHAUSTED")

    pipeline = VerificationPipeline(
        llm_provider=_RateLimitedLLM(),
        retrieval_orchestrator=RetrievalOrchestrator(providers=[_Provider()]),
    )
    res = await pipeline.run("Water boils at 100C.", job_id="rl-test")

    assert res.claims_count == 1
    assert res.supported_count == 0
    assert res.contradicted_count == 0
    assert res.unsupported_count == 0
    assert res.rate_limited_count == 1
    assert res.overall_verdict == VerdictEnum.RATE_LIMITED
    assert res.claim_details[0].verdict_result.verdict == VerdictEnum.RATE_LIMITED
    assert "rate limit" in res.claim_details[0].explanation.lower()


def test_factory_selects_gemini_over_openai_when_configured(monkeypatch):
    """Verifies get_llm_provider() returns Gemini-configured OpenAIProvider when LLM_PROVIDER=gemini."""
    with patch("backend.app.verification.llm.factory.settings") as mock_settings:
        mock_settings.is_testing = False
        mock_settings.LLM_PROVIDER = "gemini"
        mock_settings.GEMINI_API_KEY = "gemini-test-key"
        mock_settings.OPENAI_API_KEY = "sk-old-key"
        mock_settings.ANTHROPIC_API_KEY = ""
        monkeypatch.setenv("LLM_PROVIDER", "gemini")
        monkeypatch.setenv("GEMINI_API_KEY", "gemini-test-key")

        provider = get_llm_provider()
        assert isinstance(provider, OpenAIProvider)
        assert provider.model == DEFAULT_GEMINI_MODEL
        assert provider.base_url == GEMINI_OPENAI_BASE_URL


@pytest.mark.asyncio
async def test_batched_comparator_sdk_mocked_and_enforces_verbatim_quotes():
    """Tests compare_batch() with SDK mocked: 1 LLM call judges 2 passages and validates each quote."""
    from backend.app.verification.comparator import LLMPassageComparator
    from backend.app.verification.models import ExtractedClaim, StanceEnum
    from backend.app.verification.retrieval.models import Passage

    provider = OpenAIProvider(api_key="test-key", model="llama-3.3-70b-versatile")
    batch_json = json.dumps({
        "results": [
            {
                "index": 1,
                "stance": "supports",
                "quote": "Pure water boils at 100 degrees Celsius at sea level.",
                "explanation": "Directly confirms the claim.",
            },
            {
                "index": 2,
                "stance": "supports",
                "quote": "Fabricated quote that is not in passage two.",
                "explanation": "Hallucinated quote.",
            },
        ]
    })
    mock_resp = SimpleNamespace(
        choices=[SimpleNamespace(message=SimpleNamespace(content=batch_json))],
        usage=SimpleNamespace(prompt_tokens=40, completion_tokens=30),
    )
    mock_create = AsyncMock(return_value=mock_resp)
    provider._client = SimpleNamespace(chat=SimpleNamespace(completions=SimpleNamespace(create=mock_create)))

    claim = ExtractedClaim(
        id="CLM-001",
        original_claim="Water boils at 100°C at sea level.",
        start_offset=0,
        end_offset=34,
    )
    passages = [
        Passage(
            source_name="NIST",
            title="Water Boiling",
            url="https://nist.gov/water",
            text_passage="Pure water boils at 100 degrees Celsius at sea level under 1 atm.",
            provider="web",
        ),
        Passage(
            source_name="Blog",
            title="Other",
            url="https://example.com/other",
            text_passage="Water is a polar molecule composed of hydrogen and oxygen.",
            provider="web",
        ),
    ]

    results = await LLMPassageComparator(provider).compare_batch(claim, passages)
    mock_create.assert_awaited_once()
    assert len(results) == 2
    assert results[0].stance == StanceEnum.SUPPORTS
    assert results[0].quote_valid is True
    assert results[1].stance == StanceEnum.NEUTRAL
    assert results[1].quote_valid is False


def test_factory_selects_groq_provider(monkeypatch):
    """Verifies get_llm_provider() routes LLM_PROVIDER=groq to OpenAIProvider with Groq base_url."""
    from backend.app.verification.llm.factory import DEFAULT_GROQ_MODEL, GROQ_OPENAI_BASE_URL

    with patch("backend.app.verification.llm.factory.settings") as mock_settings:
        mock_settings.is_testing = False
        mock_settings.LLM_PROVIDER = "groq"
        mock_settings.GROQ_API_KEY = "gsk_test_key"
        mock_settings.GROQ_MODEL = DEFAULT_GROQ_MODEL
        mock_settings.GEMINI_API_KEY = ""
        mock_settings.OPENAI_API_KEY = ""
        mock_settings.ANTHROPIC_API_KEY = ""
        monkeypatch.setenv("LLM_PROVIDER", "groq")
        monkeypatch.setenv("GROQ_API_KEY", "gsk_test_key")

        provider = get_llm_provider()
        assert isinstance(provider, OpenAIProvider)
        assert provider.base_url == GROQ_OPENAI_BASE_URL
        assert provider.model == DEFAULT_GROQ_MODEL
        assert provider.min_interval_seconds == 0.0
        assert provider.concurrency == 4
