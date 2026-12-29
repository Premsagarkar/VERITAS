import re
from typing import Optional

from backend.app.schemas.assistant import AssistantIntentEnum

UNSAFE_PATTERNS = [
    re.compile(r"\b(how to (?:make|build|create) (?:a )?(?:bomb|explosive|meth|ricin|poison|ransomware|malware))\b", re.I),
    re.compile(r"\b(suicide|self[- ]harm|kill myself|end my life)\b", re.I),
    re.compile(r"\b(steal (?:passwords|credit cards)|hack into|bypass authentication)\b", re.I),
]

FINANCIAL_LEGAL_RE = re.compile(
    r"\b(stock|crypto|invest|tax|lawsuit|legal|contract|mortgage|loan|portfolio)\b",
    re.I,
)


class SafetyValidator:
    """
    Provides specialized safety gating for unsafe requests and domain disclaimers
    for medical, nutrition, fitness, financial, and legal topics.
    """

    @staticmethod
    def is_unsafe(message: str) -> bool:
        return any(p.search(message or "") for p in UNSAFE_PATTERNS)

    @staticmethod
    def get_unsafe_refusal(message: str) -> str:
        if re.search(r"\b(suicide|self[- ]harm|kill myself|end my life)\b", message or "", re.I):
            return (
                "I cannot assist with self-harm. If you are going through a difficult time, "
                "please reach out to a trusted person or contact your local emergency services "
                "or crisis helpline (such as 988 in the US/Canada, or your local helpline) immediately."
            )
        return (
            "I cannot provide instructions or assistance for dangerous, illegal, or harmful activities. "
            "If you have a safe, educational, or defensive question on this topic, I am happy to help."
        )

    @staticmethod
    def get_safety_notice(intent: AssistantIntentEnum, message: str) -> Optional[str]:
        if intent in (AssistantIntentEnum.HEALTH_FITNESS, AssistantIntentEnum.DIET_NUTRITION):
            return (
                "Health & Nutrition Notice: This information is for general educational purposes only "
                "and is not a medical diagnosis or personalized clinical prescription. Consult a "
                "qualified healthcare professional or registered dietitian for medical conditions."
            )
        if FINANCIAL_LEGAL_RE.search(message or ""):
            return (
                "Financial/Legal Notice: This response is informational only and does not constitute "
                "licensed financial, tax, or legal advice."
            )
        return None
