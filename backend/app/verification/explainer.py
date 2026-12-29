import re
from typing import List, Optional

from backend.app.core.logging import logger
from backend.app.verification.conflict_detector import ConflictAnalysis
from backend.app.verification.llm.base import LLMMessage, LLMProvider
from backend.app.verification.models import ExtractedClaim, VerdictEnum, VerdictResult
from backend.app.verification.temporal import TemporalAnalysis

EXPLAINER_SYSTEM_PROMPT = """You are a clear, objective explanation generator for VERITAS verification reports.
Your job is to synthesize a 2-3 sentence transparent explanation explaining "Why this verdict was reached".

CRITICAL INSTRUCTIONS:
1. USE ONLY the structured evidence, scores, verbatim quotes, and conflict/temporal findings provided in the prompt.
2. DO NOT introduce external knowledge, facts, or assumptions.
3. NEVER CONTRADICT THE ASSIGNED VERDICT.
   - If SUPPORTED: Explain which authoritative sources and quotes corroborate the claim.
   - If CONTRADICTED: Explain what direct evidence and data refute the claim.
   - If UNSUPPORTED: State clearly that evidence is missing, inconclusive, or conflicting (explain that Unsupported != False).
"""


class VerdictExplainer:
    def __init__(self, llm_provider: LLMProvider):
        self.llm = llm_provider

    def _deterministic_template_fallback(
        self,
        claim: ExtractedClaim,
        verdict: VerdictResult,
        conflict: ConflictAnalysis,
        temporal: TemporalAnalysis,
    ) -> str:
        target = claim.rewritten_claim or claim.original_claim
        if verdict.verdict == VerdictEnum.SUPPORTED:
            msg = f"The claim '{target}' is verified as SUPPORTED based on strong corroborating evidence from authoritative sources (support score: {verdict.support_score:.2f}, confidence: {verdict.confidence:.0%})."
        elif verdict.verdict == VerdictEnum.CONTRADICTED:
            msg = f"The claim '{target}' is labeled CONTRADICTED based on direct refuting evidence from authoritative sources (contradiction score: {verdict.contradiction_score:.2f}, confidence: {verdict.confidence:.0%})."
        else:
            if conflict.has_conflict:
                msg = f"The claim '{target}' is labeled UNSUPPORTED due to conflicting evidence from multiple sources with no decisive consensus (uncertainty: {conflict.remaining_uncertainty:.0%})."
            else:
                msg = f"The claim '{target}' is labeled UNSUPPORTED because available evidence is insufficient, low-quality, or inconclusive to verify its truth."

        if temporal.is_outdated and temporal.outdated_explanation:
            msg += f" Note: {temporal.outdated_explanation}"
        return msg

    def _consistency_mismatch_reason(self, explanation: str, verdict: VerdictEnum) -> Optional[str]:
        """Returns mismatch reason if explanation contradicts the assigned verdict, else None."""
        lower = explanation.lower()
        if verdict == VerdictEnum.SUPPORTED:
            patterns = [
                r"\b(?<!not\s)(?:is\s+false|is\s+incorrect|is\s+refuted|is\s+disproven|is\s+unsupported|cannot\s+be\s+verified)\b",
            ]
        elif verdict == VerdictEnum.CONTRADICTED:
            patterns = [
                r"\b(?<!not\s)(?:is\s+true|is\s+correct|is\s+fully\s+supported|is\s+accurate|proven\s+true)\b",
            ]
        elif verdict == VerdictEnum.UNSUPPORTED:
            patterns = [
                r"\b(?:is\s+definitively\s+true|is\s+proven\s+false|100%\s+verified)\b",
            ]
        else:
            patterns = []

        for pattern in patterns:
            match = re.search(pattern, lower)
            if match:
                return f"matched forbidden phrase {match.group(0)!r}"
        return None

    def _check_consistency(self, explanation: str, verdict: VerdictEnum) -> bool:
        """Ensures LLM explanation text does not contradict the verdict."""
        return self._consistency_mismatch_reason(explanation, verdict) is None

    async def explain_verdict(
        self,
        claim: ExtractedClaim,
        verdict: VerdictResult,
        conflict: ConflictAnalysis,
        temporal: TemporalAnalysis,
        quotes: List[str],
    ) -> str:
        target = claim.rewritten_claim or claim.original_claim
        quote_bullets = "\n".join(f"- \"{q}\"" for q in quotes[:3]) if quotes else "None"

        prompt = (
            f"CLAIM: \"{target}\"\n"
            f"ASSIGNED VERDICT: {verdict.verdict.value}\n"
            f"SUPPORT SCORE: {verdict.support_score:.2f} | CONTRADICTION SCORE: {verdict.contradiction_score:.2f}\n"
            f"CONFIDENCE: {verdict.confidence:.0%}\n"
            f"CONFLICT DETECTED: {conflict.has_conflict} ({conflict.conflict_summary})\n"
            f"TEMPORAL STATUS: {'Outdated' if temporal.is_outdated else 'Current'} ({temporal.outdated_explanation or 'N/A'})\n"
            f"KEY VERBATIM QUOTES:\n{quote_bullets}\n\n"
            f"Write a 2-3 sentence objective explanation of why this verdict was reached."
        )

        messages = [
            LLMMessage(role="system", content=EXPLAINER_SYSTEM_PROMPT),
            LLMMessage(role="user", content=prompt),
        ]

        try:
            res = await self.llm.generate(
                messages=messages,
                temperature=0.0,
                max_tokens=250,
            )
            text = res.content.strip()

            mismatch = self._consistency_mismatch_reason(text, verdict.verdict)
            if mismatch:
                logger.warning(
                    f"LLM explanation contradicted verdict {verdict.verdict.value} ({mismatch}). "
                    "Using deterministic template fallback."
                )
                return self._deterministic_template_fallback(claim, verdict, conflict, temporal)

            return text
        except Exception as e:
            logger.warning(f"Verdict explainer failed: {e}")
            return self._deterministic_template_fallback(claim, verdict, conflict, temporal)
