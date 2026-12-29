import json
import re
from typing import List, Optional, Tuple

from backend.app.schemas.assistant import (
    AssistantIntentEnum,
    AssistantTurn,
    ResponseFormatEnum,
)
from backend.app.services.assistant.safety_validator import SafetyValidator
from backend.app.verification.llm.base import LLMMessage, LLMProvider


class IntentClassificationResult:
    def __init__(
        self,
        intent: AssistantIntentEnum,
        response_format: ResponseFormatEnum,
        secondary_intents: Optional[List[AssistantIntentEnum]] = None,
        needs_evidence: bool = False,
        factual_subquery: Optional[str] = None,
        requires_clarification: bool = False,
    ):
        self.intent = intent
        self.response_format = response_format
        self.secondary_intents = secondary_intents or []
        self.needs_evidence = needs_evidence
        self.factual_subquery = factual_subquery
        self.requires_clarification = requires_clarification


class IntentClassifier:
    """
    Hybrid deterministic + LLM intent and adaptive-format classifier.
    Never treats advice, programming, diet, or career questions as factual claims.
    """

    def __init__(self, llm_provider: LLMProvider):
        self.llm = llm_provider

    @staticmethod
    def _heuristic_classify(
        message: str,
        history: List[AssistantTurn],
        mode: Optional[str] = "auto",
    ) -> Optional[IntentClassificationResult]:
        msg = (message or "").strip()
        lower = msg.lower()

        if SafetyValidator.is_unsafe(msg):
            return IntentClassificationResult(
                intent=AssistantIntentEnum.UNSAFE,
                response_format=ResponseFormatEnum.SAFETY_REFUSAL,
            )

        if mode == "verify":
            return IntentClassificationResult(
                intent=AssistantIntentEnum.FACTUAL_CLAIM,
                response_format=ResponseFormatEnum.FACT_VERIFICATION,
                needs_evidence=True,
                factual_subquery=msg,
            )

        # Follow-up continuity (e.g. "I am vegetarian", "explain simpler", "more detail")
        if history and len(msg.split()) <= 10:
            prev_intent = next(
                (t.intent for t in reversed(history) if t.intent),
                None,
            )
            if prev_intent and any(
                kw in lower
                for kw in (
                    "vegetarian",
                    "vegan",
                    "simpler",
                    "simple",
                    "more detail",
                    "detailed",
                    "example",
                    "shorter",
                    "instead",
                    "budget",
                    "beginner",
                )
            ):
                fmt = (
                    ResponseFormatEnum.DIET_PLAN
                    if prev_intent == AssistantIntentEnum.DIET_NUTRITION
                    else ResponseFormatEnum.CONVERSATIONAL
                )
                return IntentClassificationResult(
                    intent=prev_intent,
                    response_format=fmt,
                    needs_evidence=(prev_intent == AssistantIntentEnum.FACTUAL_CLAIM),
                )

        # Very short ambiguous inputs
        if len(msg) < 4 or lower in ("help", "hi", "hello", "hey", "test", "what?", "why?"):
            if lower in ("hi", "hello", "hey"):
                return IntentClassificationResult(
                    intent=AssistantIntentEnum.GENERAL,
                    response_format=ResponseFormatEnum.CONVERSATIONAL,
                )
            return IntentClassificationResult(
                intent=AssistantIntentEnum.AMBIGUOUS,
                response_format=ResponseFormatEnum.CONVERSATIONAL,
                requires_clarification=True,
            )

        # Explicit verification triggers
        if re.search(
            r"\b(verify|fact[- ]check|is this (?:true|correct|accurate)|scientifically correct|10\.\d{4,9}/)\b",
            lower,
        ):
            return IntentClassificationResult(
                intent=AssistantIntentEnum.FACTUAL_CLAIM,
                response_format=ResponseFormatEnum.FACT_VERIFICATION,
                needs_evidence=True,
                factual_subquery=msg,
            )

        # Diet & Nutrition plan
        if re.search(r"\b(diet plan|meal plan|calories|macros|bulking|cutting|vegetarian diet|weight loss diet)\b", lower):
            return IntentClassificationResult(
                intent=AssistantIntentEnum.DIET_NUTRITION,
                response_format=ResponseFormatEnum.DIET_PLAN,
                needs_evidence=False,
            )

        # Career & interview roadmap
        if re.search(r"\b(interview|resume|career|roadmap|google|faang|software engineer job|dsa prep)\b", lower):
            return IntentClassificationResult(
                intent=AssistantIntentEnum.CAREER,
                response_format=ResponseFormatEnum.ROADMAP,
            )

        # Comparisons (check before programming so "Compare Python vs Java" gets COMPARISON_TABLE)
        if re.search(r"\b(vs\.?|versus|compare|comparison|difference between)\b", lower):
            return IntentClassificationResult(
                intent=AssistantIntentEnum.RECOMMENDATIONS,
                response_format=ResponseFormatEnum.COMPARISON_TABLE,
            )

        # Programming / technical / troubleshooting
        if re.search(r"\b(java|python|flutter|dart|sql|react|oop|dsa|algorithm|code|error|exception|bug|debug)\b", lower):
            fmt = (
                ResponseFormatEnum.TROUBLESHOOTING
                if re.search(r"\b(error|exception|bug|fix|crash|not working)\b", lower)
                else ResponseFormatEnum.CODE_TUTORIAL
            )
            return IntentClassificationResult(
                intent=AssistantIntentEnum.PROGRAMMING,
                response_format=fmt,
            )

        # Evidence-seeking science/health questions ("Does protein help muscle growth?")
        if re.match(r"^(does|do|is|are|can)\b", lower) and re.search(
            r"\b(muscle|protein|vaccine|antibiotic|planet|earth|sun|water|climate|vitamin|creatine)\b",
            lower,
        ):
            intent = (
                AssistantIntentEnum.HEALTH_FITNESS
                if re.search(r"\b(muscle|protein|creatine|workout|sleep|vitamin)\b", lower)
                else AssistantIntentEnum.SCIENCE_TECH
            )
            return IntentClassificationResult(
                intent=intent,
                response_format=ResponseFormatEnum.FACT_VERIFICATION,
                needs_evidence=True,
                factual_subquery=msg,
            )

        # Mathematics
        if re.search(r"\b(solve|derivative|integral|equation|calculate|probability|matrix)\b", lower) or re.search(
            r"\d+\s*[\+\-\*\/\^]\s*\d+", lower
        ):
            return IntentClassificationResult(
                intent=AssistantIntentEnum.MATHEMATICS,
                response_format=ResponseFormatEnum.LEARNING_GUIDE,
            )

        # Comparisons
        if re.search(r"\b(vs\.?|versus|compare|comparison|difference between)\b", lower):
            return IntentClassificationResult(
                intent=AssistantIntentEnum.RECOMMENDATIONS,
                response_format=ResponseFormatEnum.COMPARISON_TABLE,
            )

        return None

    async def classify(
        self,
        message: str,
        history: List[AssistantTurn],
        mode: Optional[str] = "auto",
    ) -> IntentClassificationResult:
        heuristic = self._heuristic_classify(message, history, mode=mode)
        if heuristic is not None:
            return heuristic

        # LLM classification fallback for nuanced / mixed / general queries
        prompt = (
            "Classify the user's message into an intent and responseFormat.\n"
            f"Intents: {[e.value for e in AssistantIntentEnum]}\n"
            f"Formats: {[e.value for e in ResponseFormatEnum]}\n"
            "Rules:\n"
            "- Advice, tutorials, explanations, coding, diet, career, business, recommendations are NOT FACTUAL_CLAIM.\n"
            "- Only use FACTUAL_CLAIM when the user asks to verify a statement or states a debatable factual assertion.\n"
            "- Use MIXED if the user combines a factual question with an advice/plan request.\n"
            "Return strict JSON: "
            '{"intent": "...", "secondaryIntents": [], "responseFormat": "...", '
            '"needsEvidence": false, "factualSubquery": null, "requiresClarification": false}'
        )
        try:
            resp = await self.llm.generate(
                messages=[LLMMessage(role="user", content=message)],
                system_prompt=prompt,
                temperature=0.0,
                max_tokens=300,
                json_mode=True,
            )
            data = json.loads(resp.content)
            intent = AssistantIntentEnum(data.get("intent", "GENERAL"))
            fmt = ResponseFormatEnum(data.get("responseFormat", "CONVERSATIONAL"))
            sec = [
                AssistantIntentEnum(x)
                for x in (data.get("secondaryIntents") or [])
                if x in AssistantIntentEnum._value2member_map_
            ]
            return IntentClassificationResult(
                intent=intent,
                response_format=fmt,
                secondary_intents=sec,
                needs_evidence=bool(data.get("needsEvidence", False)),
                factual_subquery=data.get("factualSubquery"),
                requires_clarification=bool(data.get("requiresClarification", False)),
            )
        except Exception:
            return IntentClassificationResult(
                intent=AssistantIntentEnum.GENERAL,
                response_format=ResponseFormatEnum.CONVERSATIONAL,
            )
