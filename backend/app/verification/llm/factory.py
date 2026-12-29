import os

from backend.app.core.config import settings
from backend.app.core.logging import logger
from backend.app.verification.llm.anthropic_provider import AnthropicProvider
from backend.app.verification.llm.base import LLMProvider
from backend.app.verification.llm.fake_llm import FakeLLM
from backend.app.verification.llm.openai_provider import OpenAIProvider

GEMINI_OPENAI_BASE_URL = "https://generativelanguage.googleapis.com/v1beta/openai/"
DEFAULT_GEMINI_MODEL = "gemini-2.5-flash"
GROQ_OPENAI_BASE_URL = "https://api.groq.com/openai/v1"
DEFAULT_GROQ_MODEL = "llama-3.3-70b-versatile"


def get_llm_provider() -> LLMProvider:
    provider_name = os.getenv("LLM_PROVIDER", settings.LLM_PROVIDER).lower()

    if settings.is_testing or provider_name in ("fake", "mock"):
        return FakeLLM()

    if provider_name == "groq":
        groq_key = os.getenv("GROQ_API_KEY") or settings.GROQ_API_KEY
        if not groq_key:
            logger.error("LLM_PROVIDER is set to 'groq' but GROQ_API_KEY is not configured.")
            raise RuntimeError("GROQ_API_KEY is required when LLM_PROVIDER=groq")
        return OpenAIProvider(
            api_key=groq_key,
            model=os.getenv("GROQ_MODEL", settings.GROQ_MODEL or DEFAULT_GROQ_MODEL),
            base_url=GROQ_OPENAI_BASE_URL,
        )

    if provider_name == "gemini":
        gemini_key = os.getenv("GEMINI_API_KEY") or settings.GEMINI_API_KEY
        if not gemini_key:
            logger.error("LLM_PROVIDER is set to 'gemini' but GEMINI_API_KEY is not configured.")
            raise RuntimeError("GEMINI_API_KEY is required when LLM_PROVIDER=gemini")
        return OpenAIProvider(
            api_key=gemini_key,
            model=os.getenv("GEMINI_MODEL", DEFAULT_GEMINI_MODEL),
            base_url=GEMINI_OPENAI_BASE_URL,
        )

    if provider_name == "openai":
        return OpenAIProvider(api_key=settings.OPENAI_API_KEY)

    if provider_name == "anthropic":
        return AnthropicProvider(api_key=settings.ANTHROPIC_API_KEY)

    if settings.GEMINI_API_KEY:
        return OpenAIProvider(
            api_key=settings.GEMINI_API_KEY,
            model=os.getenv("GEMINI_MODEL", DEFAULT_GEMINI_MODEL),
            base_url=GEMINI_OPENAI_BASE_URL,
        )

    if settings.OPENAI_API_KEY:
        return OpenAIProvider(api_key=settings.OPENAI_API_KEY)

    if settings.ANTHROPIC_API_KEY:
        return AnthropicProvider(api_key=settings.ANTHROPIC_API_KEY)

    return FakeLLM()
