import asyncio
import os
import time
from typing import List, Optional

import anthropic
from backend.app.core.logging import logger
from backend.app.verification.llm.base import LLMMessage, LLMResponse

# Model pricing per 1M tokens (Sonnet 3.5: $3 in, $15 out)
MODEL_PRICING = {
    "claude-3-5-sonnet-20241022": {"input": 3.00 / 1_000_000, "output": 15.00 / 1_000_000},
    "claude-3-haiku-20240307": {"input": 0.25 / 1_000_000, "output": 1.25 / 1_000_000},
    "default": {"input": 3.00 / 1_000_000, "output": 15.00 / 1_000_000},
}


class AnthropicProvider:
    def __init__(
        self,
        api_key: Optional[str] = None,
        model: Optional[str] = None,
        timeout: float = 30.0,
        max_retries: int = 3,
    ):
        self.api_key = api_key or os.getenv("ANTHROPIC_API_KEY", "")
        self.model = model or os.getenv("ANTHROPIC_MODEL", "claude-3-5-sonnet-20241022")
        self.timeout = timeout
        self.max_retries = max_retries
        self._client: Optional[anthropic.AsyncAnthropic] = None

    @property
    def client(self) -> anthropic.AsyncAnthropic:
        if self._client is None:
            self._client = anthropic.AsyncAnthropic(
                api_key=self.api_key or "mock-key",
                timeout=self.timeout,
            )
        return self._client

    def _calculate_cost(self, prompt_tokens: int, completion_tokens: int) -> float:
        pricing = MODEL_PRICING.get(self.model, MODEL_PRICING["default"])
        cost = (prompt_tokens * pricing["input"]) + (completion_tokens * pricing["output"])
        return round(cost, 6)

    async def generate(
        self,
        messages: List[LLMMessage],
        temperature: float = 0.0,
        max_tokens: int = 2048,
        json_mode: bool = False,
        system_prompt: Optional[str] = None,
    ) -> LLMResponse:
        system = system_prompt or ""
        anthropic_messages = []

        for msg in messages:
            if msg.role == "system":
                system = f"{system}\n{msg.content}".strip()
            else:
                anthropic_messages.append({"role": msg.role, "content": msg.content})

        if json_mode and system:
            system += "\nOutput ONLY valid JSON without markdown formatting or code blocks."

        start_time = time.perf_counter()
        last_exception = None

        for attempt in range(1, self.max_retries + 1):
            try:
                kwargs = {
                    "model": self.model,
                    "max_tokens": max_tokens,
                    "messages": anthropic_messages,
                }
                if system:
                    kwargs["system"] = system

                res = await self.client.messages.create(**kwargs)
                latency_ms = int((time.perf_counter() - start_time) * 1000)

                content = ""
                if res.content and len(res.content) > 0:
                    content = res.content[0].text

                prompt_tokens = res.usage.input_tokens
                completion_tokens = res.usage.output_tokens
                total_tokens = prompt_tokens + completion_tokens
                cost = self._calculate_cost(prompt_tokens, completion_tokens)

                logger.info(
                    f"Anthropic LLM call succeeded ({self.model})",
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
            except Exception as e:
                last_exception = e
                logger.warning(f"Anthropic LLM attempt {attempt}/{self.max_retries} failed: {e}")
                if attempt < self.max_retries:
                    await asyncio.sleep(0.5 * (2 ** (attempt - 1)))

        raise RuntimeError(f"Anthropic LLM call failed after {self.max_retries} attempts: {last_exception}")
