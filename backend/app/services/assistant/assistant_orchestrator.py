import re
import threading
import uuid
from typing import Any, Dict, List, Optional

from backend.app.core.logging import logger
from backend.app.schemas.assistant import (
    AssistantChatRequest,
    AssistantChatResponse,
    AssistantIntentEnum,
    AssistantTurn,
    ResponseFormatEnum,
)
from backend.app.services.assistant.intent_classifier import IntentClassifier
from backend.app.services.assistant.safety_validator import SafetyValidator
from backend.app.services.citation_service import DOI_PATTERN, URL_PATTERN, CitationService
from backend.app.services.firestore_service import FirestoreService
from backend.app.verification.llm.base import LLMMessage, LLMProvider
from backend.app.verification.llm.factory import get_llm_provider
from backend.app.verification.models import StanceEnum
from backend.app.verification.pipeline import VerificationPipeline
from backend.app.verification.retrieval.orchestrator import RetrievalOrchestrator

FORMAT_INSTRUCTIONS: Dict[ResponseFormatEnum, str] = {
    ResponseFormatEnum.DIET_PLAN: (
        "Format as a structured nutrition plan using Markdown headings, a clean Markdown meal schedule table "
        "(Meal | Timing | Foods | Approx Protein/Calories), hydration guidance, and 2-3 brief questions "
        "about age, weight, goal, allergies, or dietary preferences to personalize further."
    ),
    ResponseFormatEnum.CODE_TUTORIAL: (
        "Format as a clear technical guide with intuition, key concepts, runnable fenced code blocks "
        "(with language tags like ```java or ```python), and a short practice exercise."
    ),
    ResponseFormatEnum.ROADMAP: (
        "Format as a phased preparation roadmap with timelines/milestones, core topics, "
        "practical drills, and realistic advice."
    ),
    ResponseFormatEnum.LEARNING_GUIDE: (
        "Format with clear step-by-step concepts, worked examples, and a quick self-check."
    ),
    ResponseFormatEnum.COMPARISON_TABLE: (
        "Format with a clear Markdown comparison table (Option | Pros | Cons | Best For) followed by a practical recommendation."
    ),
    ResponseFormatEnum.RECOMMENDATIONS: (
        "Format as ranked options with concise reasoning and trade-offs."
    ),
    ResponseFormatEnum.TROUBLESHOOTING: (
        "Format with likely root causes, diagnostic checks, and step-by-step fixes."
    ),
    ResponseFormatEnum.CONVERSATIONAL: (
        "Provide a clear, well-organized, practical Markdown response."
    ),
}


class AssistantOrchestrator:
    """
    Universal AI Assistant orchestrator with intent routing, adaptive formatting,
    conversation continuity, safety gating, and real VERITAS evidence verification.
    """

    _lock = threading.Lock()
    _conversations: Dict[str, List[AssistantTurn]] = {}

    def __init__(
        self,
        llm_provider: Optional[LLMProvider] = None,
        retrieval_orchestrator: Optional[RetrievalOrchestrator] = None,
    ):
        self.llm = llm_provider or get_llm_provider()
        self.classifier = IntentClassifier(self.llm)
        self.retrieval = retrieval_orchestrator or RetrievalOrchestrator()

    @classmethod
    def get_history(cls, conversation_id: str) -> List[AssistantTurn]:
        with cls._lock:
            return list(cls._conversations.get(conversation_id, []))

    @classmethod
    def append_turns(cls, conversation_id: str, turns: List[AssistantTurn]) -> None:
        with cls._lock:
            buf = cls._conversations.setdefault(conversation_id, [])
            buf.extend(turns)
            if len(buf) > 30:
                cls._conversations[conversation_id] = buf[-30:]

    async def _run_evidence_verification(
        self,
        query: str,
    ) -> tuple[Dict[str, Any], List[Dict[str, Any]]]:
        """
        Runs VERITAS's real VerificationPipeline (or CitationService if DOI/URL is present)
        and returns (verification_summary, citations_list).
        """
        doi_m = DOI_PATTERN.search(query)
        url_m = URL_PATTERN.search(query.strip())
        if doi_m or url_m:
            cs = CitationService()
            cit_res = await cs.verify_citation(
                claim=query,
                doi=doi_m.group(1) if doi_m else None,
                url=url_m.group(0) if url_m else None,
            )
            citations = []
            if cit_res.resolvedSourceUrl:
                citations.append(
                    {
                        "title": cit_res.sourceTitle or cit_res.resolvedSourceUrl,
                        "url": cit_res.resolvedSourceUrl,
                        "quote": cit_res.extractedQuote,
                        "stance": cit_res.stance,
                        "sourceType": cit_res.sourceType,
                    }
                )
            return (
                {
                    "verdict": cit_res.verdict.value,
                    "confidenceScore": cit_res.confidenceScore,
                    "explanation": cit_res.explanation,
                    "claimCount": 1,
                },
                citations,
            )

        pipeline = VerificationPipeline(
            llm_provider=self.llm,
            retrieval_orchestrator=self.retrieval,
        )
        res = await pipeline.run(text=query, job_id=f"asst-{uuid.uuid4().hex[:8]}")
        citations: List[Dict[str, Any]] = []
        seen_urls = set()
        claims_out = []
        for cd in res.claim_details:
            claims_out.append(
                {
                    "claim": cd.claim.original_claim,
                    "verdict": cd.verdict_result.verdict.value,
                    "explanation": cd.explanation,
                }
            )
            for ev in cd.evidence_items:
                if ev.stance in (StanceEnum.SUPPORTS, StanceEnum.CONTRADICTS) and ev.source_url not in seen_urls:
                    seen_urls.add(ev.source_url)
                    citations.append(
                        {
                            "title": ev.source_title or ev.source_url,
                            "url": ev.source_url,
                            "quote": ev.verbatim_quote or ev.text_passage[:180],
                            "stance": ev.stance.value,
                            "sourceType": ev.source_type,
                        }
                    )

        verif_dict = {
            "verdict": res.overall_verdict.value,
            "confidenceScore": round(res.overall_confidence, 3),
            "claimCount": res.claims_count,
            "supportedCount": res.supported_count,
            "contradictedCount": res.contradicted_count,
            "unsupportedCount": res.unsupported_count,
            "claims": claims_out,
        }
        if res.claims_count == 0 and not citations:
            passages, _ = await self.retrieval.retrieve_for_query(query, limit_per_provider=2)
            for p in passages[:4]:
                if p.url and p.url not in seen_urls:
                    seen_urls.add(p.url)
                    citations.append(
                        {
                            "title": p.title or p.url,
                            "url": p.url,
                            "quote": (p.text_passage or "")[:180],
                            "stance": "supports",
                            "sourceType": p.provider,
                        }
                    )
            return None, citations
        return verif_dict, citations[:8]

    async def handle_chat(
        self,
        payload: AssistantChatRequest,
        user_id: str,
    ) -> AssistantChatResponse:
        conv_id = payload.conversationId or str(uuid.uuid4())
        stored_history = self.get_history(conv_id)
        history = stored_history if stored_history else list(payload.history)

        classified = await self.classifier.classify(
            payload.message,
            history,
            mode=payload.mode,
        )

        # 1. Unsafe request gate
        if classified.intent == AssistantIntentEnum.UNSAFE:
            refusal = SafetyValidator.get_unsafe_refusal(payload.message)
            self.append_turns(
                conv_id,
                [
                    AssistantTurn(role="user", content=payload.message, intent=AssistantIntentEnum.UNSAFE),
                    AssistantTurn(role="assistant", content=refusal, intent=AssistantIntentEnum.UNSAFE),
                ],
            )
            return AssistantChatResponse(
                conversationId=conv_id,
                intent=AssistantIntentEnum.UNSAFE,
                responseFormat=ResponseFormatEnum.SAFETY_REFUSAL,
                answer=refusal,
                isUnsafe=True,
            )

        # 2. Ambiguous short prompt clarification
        if classified.requires_clarification:
            clarify_msg = (
                "Could you share a bit more detail about what you need? For example, you can ask me to:\n"
                "- **Create a plan or guide** (e.g., gym diet plan, Java OOP, interview roadmap)\n"
                "- **Verify a factual claim or DOI/URL** with real external evidence\n"
                "- **Troubleshoot code or compare options**"
            )
            self.append_turns(
                conv_id,
                [
                    AssistantTurn(role="user", content=payload.message, intent=AssistantIntentEnum.AMBIGUOUS),
                    AssistantTurn(role="assistant", content=clarify_msg, intent=AssistantIntentEnum.AMBIGUOUS),
                ],
            )
            return AssistantChatResponse(
                conversationId=conv_id,
                intent=AssistantIntentEnum.AMBIGUOUS,
                responseFormat=ResponseFormatEnum.CONVERSATIONAL,
                answer=clarify_msg,
                requiresClarification=True,
                followUpQuestions=[
                    "Give me a vegetarian gym diet plan",
                    "Explain Java OOP with code examples",
                    "Verify: Jupiter is the largest planet in our solar system",
                ],
            )

        safety_notice = SafetyValidator.get_safety_notice(classified.intent, payload.message)
        verification_data: Optional[Dict[str, Any]] = None
        citations: List[Dict[str, Any]] = []

        # 3. Evidence verification when factual claim or evidence-backed question
        if classified.needs_evidence or classified.intent in (
            AssistantIntentEnum.FACTUAL_CLAIM,
            AssistantIntentEnum.MIXED,
        ):
            target_query = classified.factual_subquery or payload.message
            try:
                verification_data, citations = await self._run_evidence_verification(target_query)
            except Exception as ver_err:
                logger.warning(f"Assistant evidence verification warning: {ver_err}")

        # 4. Generate adaptive formatted answer
        if classified.intent == AssistantIntentEnum.FACTUAL_CLAIM and verification_data is not None:
            verdict_val = verification_data.get("verdict", "UNSUPPORTED")
            lines = [f"### Fact-Check Verdict: **{verdict_val}**"]
            if verification_data.get("claims"):
                for c in verification_data["claims"]:
                    lines.append(f"- **{c['claim']}** -> `{c['verdict']}`\n  {c.get('explanation', '')}")
            elif verification_data.get("explanation"):
                lines.append(verification_data["explanation"])
            if citations:
                lines.append("\n### Verified Sources")
                for cit in citations[:5]:
                    q_part = f' — *"{cit["quote"]}"*' if cit.get("quote") else ""
                    lines.append(f"- [{cit['title']}]({cit['url']}) (`{cit['stance']}`){q_part}")
            answer_text = "\n".join(lines)
        else:
            mode_note = ""
            if payload.mode == "explain_simpler":
                mode_note = "Rewrite/explain the answer in much simpler, beginner-friendly language."
            elif payload.mode == "more_detail":
                mode_note = "Provide deeper technical/practical detail and concrete examples."

            fmt_guide = FORMAT_INSTRUCTIONS.get(
                classified.response_format,
                FORMAT_INSTRUCTIONS[ResponseFormatEnum.CONVERSATIONAL],
            )
            evidence_ctx = ""
            if citations:
                cite_lines = [
                    f"- {c['title']} ({c['url']}): {c.get('quote', '')}"
                    for c in citations[:4]
                ]
                evidence_ctx = "\n\nUse these retrieved real sources (cite URLs accurately, never invent citations):\n" + "\n".join(cite_lines)

            sys_prompt = (
                "You are VERITAS, an intelligent, helpful universal AI assistant with evidence intelligence.\n"
                f"Detected user intent: {classified.intent.value}.\n"
                f"{fmt_guide}\n"
                f"{mode_note}\n"
                "Do NOT label advice, programming, diet, or career answers as UNSUPPORTED.\n"
                "Maintain continuity with the conversation history when the user refines or follows up."
                f"{evidence_ctx}"
            )
            llm_msgs = [
                LLMMessage(role=t.role, content=t.content)
                for t in history[-8:]
                if t.role in ("user", "assistant")
            ]
            llm_msgs.append(LLMMessage(role="user", content=payload.message))
            llm_resp = await self.llm.generate(
                messages=llm_msgs,
                system_prompt=sys_prompt,
                temperature=0.3,
                max_tokens=1800,
            )
            answer_text = llm_resp.content.strip()

        follow_ups = self._default_follow_ups(classified.intent)
        self.append_turns(
            conv_id,
            [
                AssistantTurn(role="user", content=payload.message, intent=classified.intent),
                AssistantTurn(role="assistant", content=answer_text, intent=classified.intent),
            ],
        )

        # Persist conversation metadata safely if Firestore is available
        try:
            fs = FirestoreService.get_instance()
            if fs._client is not None:
                fs._client.collection("assistant_conversations").document(conv_id).set(
                    {
                        "id": conv_id,
                        "ownerId": user_id,
                        "lastIntent": classified.intent.value,
                        "turns": [t.model_dump() for t in self.get_history(conv_id)],
                    }
                )
        except Exception:
            pass

        return AssistantChatResponse(
            conversationId=conv_id,
            intent=classified.intent,
            secondaryIntents=classified.secondary_intents,
            responseFormat=classified.response_format,
            answer=answer_text,
            safetyNotice=safety_notice,
            followUpQuestions=follow_ups,
            verification=verification_data,
            citations=citations,
        )

    @staticmethod
    def _default_follow_ups(intent: AssistantIntentEnum) -> List[str]:
        if intent == AssistantIntentEnum.DIET_NUTRITION:
            return ["I am vegetarian", "Make this a budget-friendly plan", "Explain simpler"]
        if intent == AssistantIntentEnum.PROGRAMMING:
            return ["Show another example", "Explain simpler", "More detail"]
        if intent == AssistantIntentEnum.CAREER:
            return ["Give me a 4-week study schedule", "Mock interview questions", "More detail"]
        if intent == AssistantIntentEnum.FACTUAL_CLAIM:
            return ["Show more sources", "Explain simpler"]
        return ["Explain simpler", "Give more detail", "Verify with sources"]
