from typing import List, Optional

from backend.app.verification.llm.base import LLMMessage, LLMResponse


class FakeLLM:
    def __init__(
        self,
        default_response: str = '{"claims": []}',
        response_queue: Optional[List[str]] = None,
        should_fail: bool = False,
        error_message: str = "Simulated FakeLLM error",
    ):
        self.default_response = default_response
        self.response_queue: List[str] = list(response_queue) if response_queue else []
        self.should_fail = should_fail
        self.error_message = error_message
        self.call_history: List[List[LLMMessage]] = []

    async def generate(
        self,
        messages: List[LLMMessage],
        temperature: float = 0.0,
        max_tokens: int = 2048,
        json_mode: bool = False,
        system_prompt: Optional[str] = None,
    ) -> LLMResponse:
        self.call_history.append(messages)

        if self.should_fail:
            raise RuntimeError(self.error_message)

        if self.response_queue:
            content = self.response_queue.pop(0)
        else:
            content = self.default_response

        # Synthetic token and latency counts
        prompt_tokens = sum(len(m.content.split()) for m in messages) + (len(system_prompt.split()) if system_prompt else 0)
        completion_tokens = len(content.split())

        return LLMResponse(
            content=content,
            prompt_tokens=prompt_tokens,
            completion_tokens=completion_tokens,
            total_tokens=prompt_tokens + completion_tokens,
            cost_usd=0.0,
            model="fake-llm-v1",
            latency_ms=10,
        )
