import asyncio
import os
import re
import time
from typing import List, Optional

import openai
from backend.app.core.logging import logger
from backend.app.verification.llm.base import LLMMessage, LLMResponse

MODEL_PRICING = {
    "gpt-4o": {"input": 2.50 / 1_000_000, "output": 10.00 / 1_000_000},
    "gpt-4o-mini": {"input": 0.15 / 1_000_000, "output": 0.60 / 1_000_000},
    "default": {"input": 0.15 / 1_000_000, "output": 0.60 / 1_000_000},
}


class OpenAIProvider:
    def __init__(
        self,
        api_key: Optional[str] = None,
        model: Optional[str] = None,
        base_url: Optional[str] = None,
        timeout: float = 30.0,
        max_retries: Optional[int] = None,
        min_interval_seconds: Optional[float] = None,
        concurrency: Optional[int] = None,
    ):
        self.api_key = api_key or os.getenv("OPENAI_API_KEY", "")
        self.model = model or os.getenv("OPENAI_MODEL", "gpt-4o-mini")
        self.base_url = base_url
        self.timeout = timeout
        is_gemini = bool(base_url and "generativelanguage.googleapis.com" in base_url)
        self.max_retries = max_retries if max_retries is not None else (5 if is_gemini else 3)

        env_interval = os.getenv("LLM_MIN_CALL_INTERVAL") or (
            os.getenv("GEMINI_MIN_CALL_INTERVAL") if is_gemini else None
        )
        if min_interval_seconds is not None:
            self.min_interval_seconds = min_interval_seconds
        elif env_interval:
            self.min_interval_seconds = float(env_interval)
        else:
            self.min_interval_seconds = 4.1 if is_gemini else 0.0

        env_conc = os.getenv("LLM_CONCURRENCY")
        if concurrency is not None:
            self.concurrency = max(1, concurrency)
        elif env_conc:
            self.concurrency = max(1, int(env_conc))
        else:
            self.concurrency = 1 if is_gemini else 4

        self._client: Optional[openai.AsyncOpenAI] = None
        self._semaphore: Optional[asyncio.Semaphore] = None
        self._last_call_ts: float = 0.0

    @property
    def client(self) -> openai.AsyncOpenAI:
        if self._client is None:
            kwargs = {
                "api_key": self.api_key or "mock-key",
                "timeout": self.timeout,
            }
            if self.base_url:
                kwargs["base_url"] = self.base_url
            self._client = openai.AsyncOpenAI(**kwargs)
        return self._client

    def _calculate_cost(self, prompt_tokens: int, completion_tokens: int) -> float:
        pricing = MODEL_PRICING.get(self.model, MODEL_PRICING["default"])
        cost = (prompt_tokens * pricing["input"]) + (completion_tokens * pricing["output"])
        return round(cost, 6)

    def _rate_limit_backoff(self, err: Exception, attempt: int) -> float:
        """Respects server-suggested retry delay when present, otherwise uses exponential backoff."""
        err_str = str(err)
        for pattern in (
            r"retry in (\d+(?:\.\d+)?)s",
            r"retryDelay['\"]?\s*:\s*['\"](\d+(?:\.\d+)?)s",
        ):
            match = re.search(pattern, err_str, re.IGNORECASE)
            if match:
                delay = float(match.group(1))
                if delay > 120.0:
                    raise RuntimeError(f"Daily/long-term LLM quota exhausted (retry in {delay:.0f}s): {err}")
                return min(90.0, max(5.0, delay + 1.5))
        return min(90.0, float(5 * (2 ** (attempt - 1))))

    def _get_semaphore(self) -> asyncio.Semaphore:
        if self._semaphore is None:
            self._semaphore = asyncio.Semaphore(self.concurrency)
        return self._semaphore

    async def generate(
        self,
        messages: List[LLMMessage],
        temperature: float = 0.0,
        max_tokens: int = 2048,
        json_mode: bool = False,
        system_prompt: Optional[str] = None,
    ) -> LLMResponse:
        openai_messages = []
        if system_prompt:
            openai_messages.append({"role": "system", "content": system_prompt})

        for msg in messages:
            openai_messages.append({"role": msg.role, "content": msg.content})

        if json_mode:
            has_json_word = any(
                "json" in m.get("content", "").lower() for m in openai_messages
            )
            if not has_json_word:
                if openai_messages and openai_messages[0]["role"] == "system":
                    openai_messages[0]["content"] += " Please respond in valid JSON format."
                else:
                    openai_messages.insert(
                        0, {"role": "system", "content": "You are a helpful assistant. Please respond in valid JSON format."}
                    )

        start_time = time.perf_counter()
        last_exception = None

        for attempt in range(1, self.max_retries + 1):
            try:
                kwargs = {
                    "model": self.model,
                    "max_tokens": max_tokens,
                    "temperature": temperature,
                    "messages": openai_messages,
                }
                if json_mode:
                    kwargs["response_format"] = {"type": "json_object"}

                async with self._get_semaphore():
                    if self.min_interval_seconds > 0 and self._last_call_ts > 0:
                        elapsed = time.perf_counter() - self._last_call_ts
                        if elapsed < self.min_interval_seconds:
                            await asyncio.sleep(self.min_interval_seconds - elapsed)
                    self._last_call_ts = time.perf_counter()
                    res = await self.client.chat.completions.create(**kwargs)
                latency_ms = int((time.perf_counter() - start_time) * 1000)

                content = ""
                if res.choices and len(res.choices) > 0:
                    content = res.choices[0].message.content or ""

                if json_mode and content:
                    stripped = content.strip()
                    if stripped.startswith("```json"):
                        stripped = stripped[7:]
                    elif stripped.startswith("```"):
                        stripped = stripped[3:]
                    if stripped.endswith("```"):
                        stripped = stripped[:-3]
                    content = stripped.strip()

                prompt_tokens = res.usage.prompt_tokens if res.usage else 0
                completion_tokens = res.usage.completion_tokens if res.usage else 0
                total_tokens = prompt_tokens + completion_tokens
                cost = self._calculate_cost(prompt_tokens, completion_tokens)

                logger.info(
                    f"OpenAI LLM call succeeded ({self.model})",
                    extra={
                        "model": self.model,
                        "tokens_prompt": prompt_tokens,
                        "tokens_completion": completion_tokens,
                        "tokens_total": total_tokens,
                        "cost_usd": cost,
                        "latency_ms": latency_ms,
                    },
                )

                return LLMResponse(
                    content=content,
                    prompt_tokens=prompt_tokens,
                    completion_tokens=completion_tokens,
                    total_tokens=total_tokens,
                    cost_usd=cost,
                    model=self.model,
                    latency_ms=latency_ms,
                )
            except openai.RateLimitError as e:
                last_exception = e
                backoff = self._rate_limit_backoff(e, attempt)
                logger.warning(
                    f"LLM rate limit (HTTP 429) for {self.model} on attempt {attempt}/{self.max_retries}; "
                    f"retrying in {backoff:.1f}s: {e}"
                )
                if attempt < self.max_retries:
                    await asyncio.sleep(backoff)
            except Exception as e:
                last_exception = e
                is_rate_limit = getattr(e, "status_code", None) == 429 or "429" in str(e)
                backoff = self._rate_limit_backoff(e, attempt) if is_rate_limit else 2 ** (attempt - 1)
                if is_rate_limit:
                    logger.warning(
                        f"LLM rate limit (HTTP 429) for {self.model} on attempt {attempt}/{self.max_retries}; "
                        f"retrying in {backoff:.1f}s: {e}"
                    )
                else:
                    logger.warning(
                        f"OpenAI-compatible call attempt {attempt}/{self.max_retries} failed ({self.model}): {e}"
                    )
                if attempt < self.max_retries:
                    await asyncio.sleep(backoff)

        logger.error(
            f"OpenAI all {self.max_retries} attempts failed: {last_exception}"
        )
        raise RuntimeError(f"OpenAI completion failed: {last_exception}")
