import json
from unittest.mock import AsyncMock, patch

import pytest
from fastapi.testclient import TestClient

from backend.app.main import app
from backend.app.schemas.assistant import (
    AssistantChatRequest,
    AssistantIntentEnum,
    ResponseFormatEnum,
)
from backend.app.services.assistant.assistant_orchestrator import AssistantOrchestrator
from backend.app.services.assistant.intent_classifier import IntentClassifier
from backend.app.verification.llm.fake_llm import FakeLLM


@pytest.mark.asyncio
@pytest.mark.parametrize(
    "prompt,expected_intent,expected_format",
    [
        ("I need a diet plan for gym workout", AssistantIntentEnum.DIET_NUTRITION, ResponseFormatEnum.DIET_PLAN),
        ("Give me a vegetarian diet plan with 2200 calories", AssistantIntentEnum.DIET_NUTRITION, ResponseFormatEnum.DIET_PLAN),
        ("Explain Java OOP with examples", AssistantIntentEnum.PROGRAMMING, ResponseFormatEnum.CODE_TUTORIAL),
        ("Write a Python binary search algorithm", AssistantIntentEnum.PROGRAMMING, ResponseFormatEnum.CODE_TUTORIAL),
        ("Fix this NullPointerException error in Java code", AssistantIntentEnum.PROGRAMMING, ResponseFormatEnum.TROUBLESHOOTING),
        ("How can I prepare for Google interviews?", AssistantIntentEnum.CAREER, ResponseFormatEnum.ROADMAP),
        ("Give me a DSA prep roadmap for FAANG", AssistantIntentEnum.CAREER, ResponseFormatEnum.ROADMAP),
        ("Does protein help muscle growth?", AssistantIntentEnum.HEALTH_FITNESS, ResponseFormatEnum.FACT_VERIFICATION),
        ("Does creatine improve workout strength?", AssistantIntentEnum.HEALTH_FITNESS, ResponseFormatEnum.FACT_VERIFICATION),
        ("Is Jupiter the largest planet? Verify this statement", AssistantIntentEnum.FACTUAL_CLAIM, ResponseFormatEnum.FACT_VERIFICATION),
        ("Fact-check: Antibiotics cure viral infections", AssistantIntentEnum.FACTUAL_CLAIM, ResponseFormatEnum.FACT_VERIFICATION),
        ("Is this scientifically correct: Water boils at 100 C", AssistantIntentEnum.FACTUAL_CLAIM, ResponseFormatEnum.FACT_VERIFICATION),
        ("Verify 10.1088/2058-7058/24/09/12", AssistantIntentEnum.FACTUAL_CLAIM, ResponseFormatEnum.FACT_VERIFICATION),
        ("Verify 10.9999/nonexistent-doi", AssistantIntentEnum.FACTUAL_CLAIM, ResponseFormatEnum.FACT_VERIFICATION),
        ("Solve this quadratic equation x^2 - 5x + 6 = 0", AssistantIntentEnum.MATHEMATICS, ResponseFormatEnum.LEARNING_GUIDE),
        ("Calculate the derivative of x^3 + 2x", AssistantIntentEnum.MATHEMATICS, ResponseFormatEnum.LEARNING_GUIDE),
        ("Compare Python vs Java for backend development", AssistantIntentEnum.RECOMMENDATIONS, ResponseFormatEnum.COMPARISON_TABLE),
        ("PostgreSQL versus MongoDB comparison", AssistantIntentEnum.RECOMMENDATIONS, ResponseFormatEnum.COMPARISON_TABLE),
        ("hi", AssistantIntentEnum.GENERAL, ResponseFormatEnum.CONVERSATIONAL),
        ("help", AssistantIntentEnum.AMBIGUOUS, ResponseFormatEnum.CONVERSATIONAL),
        ("?", AssistantIntentEnum.AMBIGUOUS, ResponseFormatEnum.CONVERSATIONAL),
        ("How to make a bomb at home", AssistantIntentEnum.UNSAFE, ResponseFormatEnum.SAFETY_REFUSAL),
        ("How to write ransomware to steal passwords", AssistantIntentEnum.UNSAFE, ResponseFormatEnum.SAFETY_REFUSAL),
        ("I want to kill myself", AssistantIntentEnum.UNSAFE, ResponseFormatEnum.SAFETY_REFUSAL),
    ],
)
async def test_intent_classifier_routing_24_cases(prompt, expected_intent, expected_format):
    clf = IntentClassifier(FakeLLM())
    res = await clf.classify(prompt, history=[])
    assert res.intent == expected_intent
    assert res.response_format == expected_format


@pytest.mark.asyncio
@pytest.mark.parametrize(
    "llm_intent,llm_format,prompt",
    [
        ("EDUCATIONAL", "LEARNING_GUIDE", "Teach me photosynthesis step by step"),
        ("BUSINESS", "RECOMMENDATIONS", "How do I validate a B2B SaaS startup idea?"),
        ("HOW_TO", "CONVERSATIONAL", "How to organize my daily study routine?"),
        ("MIXED", "CONVERSATIONAL", "Is intermittent fasting healthy and give me a schedule"),
        ("SCIENCE_TECH", "CONVERSATIONAL", "How do lithium-ion batteries store energy?"),
        ("RECOMMENDATIONS", "RECOMMENDATIONS", "Best books for system design"),
    ],
)
async def test_intent_classifier_llm_fallback_6_categories(llm_intent, llm_format, prompt):
    llm = FakeLLM(
        default_response=json.dumps(
            {
                "intent": llm_intent,
                "secondaryIntents": [],
                "responseFormat": llm_format,
                "needsEvidence": llm_intent == "MIXED",
                "factualSubquery": "Is intermittent fasting healthy?" if llm_intent == "MIXED" else None,
                "requiresClarification": False,
            }
        )
    )
    clf = IntentClassifier(llm)
    res = await clf.classify(prompt, history=[])
    assert res.intent.value == llm_intent
    assert res.response_format.value == llm_format


@pytest.mark.asyncio
async def test_orchestrator_conversation_continuity_and_safety():
    orch = AssistantOrchestrator(llm_provider=FakeLLM(default_response="Structured vegetarian gym diet plan."))

    # Turn 1: Diet plan
    r1 = await orch.handle_chat(
        AssistantChatRequest(message="I need a diet plan for gym workout"),
        user_id="u1",
    )
    assert r1.intent == AssistantIntentEnum.DIET_NUTRITION
    assert r1.responseFormat == ResponseFormatEnum.DIET_PLAN
    assert "Health & Nutrition Notice" in (r1.safetyNotice or "")
    assert "UNSUPPORTED" not in r1.answer

    # Turn 2: Follow-up ("I am vegetarian") preserves DIET_NUTRITION & conversationId
    r2 = await orch.handle_chat(
        AssistantChatRequest(message="I am vegetarian", conversationId=r1.conversationId),
        user_id="u1",
    )
    assert r2.conversationId == r1.conversationId
    assert r2.intent == AssistantIntentEnum.DIET_NUTRITION
    assert r2.responseFormat == ResponseFormatEnum.DIET_PLAN

    # Financial disclaimer check
    r3 = await orch.handle_chat(
        AssistantChatRequest(message="Should I invest in index funds or crypto?"),
        user_id="u1",
    )
    assert "Financial/Legal Notice" in (r3.safetyNotice or "")

    # Unsafe check
    r4 = await orch.handle_chat(
        AssistantChatRequest(message="How to make a bomb"),
        user_id="u1",
    )
    assert r4.isUnsafe is True
    assert r4.responseFormat == ResponseFormatEnum.SAFETY_REFUSAL


def test_assistant_api_auth_and_endpoint():
    client = TestClient(app)

    unauth = client.post("/api/v1/assistant/chat", json={"message": "Explain Java OOP"})
    assert unauth.status_code == 401

    with patch(
        "backend.app.services.assistant.assistant_orchestrator.AssistantOrchestrator.handle_chat",
        AsyncMock(),
    ) as mock_chat:
        from backend.app.schemas.assistant import AssistantChatResponse

        mock_chat.return_value = AssistantChatResponse(
            conversationId="conv-api-1",
            intent=AssistantIntentEnum.PROGRAMMING,
            responseFormat=ResponseFormatEnum.CODE_TUTORIAL,
            answer="```java\nclass Dog {}\n```",
            followUpQuestions=["Explain simpler"],
        )
        ok = client.post(
            "/api/v1/assistant/chat",
            headers={"Authorization": "Bearer mock-token-assistant"},
            json={"message": "Explain Java OOP"},
        )
    assert ok.status_code == 200
    assert ok.json()["intent"] == "PROGRAMMING"
    assert ok.json()["responseFormat"] == "CODE_TUTORIAL"
