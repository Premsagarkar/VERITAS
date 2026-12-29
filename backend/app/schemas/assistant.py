from enum import Enum
from typing import Any, Dict, List, Optional

from pydantic import BaseModel, Field


class AssistantIntentEnum(str, Enum):
    GENERAL = "GENERAL"
    EDUCATIONAL = "EDUCATIONAL"
    PROGRAMMING = "PROGRAMMING"
    CAREER = "CAREER"
    HEALTH_FITNESS = "HEALTH_FITNESS"
    DIET_NUTRITION = "DIET_NUTRITION"
    SCIENCE_TECH = "SCIENCE_TECH"
    BUSINESS = "BUSINESS"
    RECOMMENDATIONS = "RECOMMENDATIONS"
    HOW_TO = "HOW_TO"
    MATHEMATICS = "MATHEMATICS"
    FACTUAL_CLAIM = "FACTUAL_CLAIM"
    MIXED = "MIXED"
    AMBIGUOUS = "AMBIGUOUS"
    UNSAFE = "UNSAFE"


class ResponseFormatEnum(str, Enum):
    CONVERSATIONAL = "CONVERSATIONAL"
    DIET_PLAN = "DIET_PLAN"
    LEARNING_GUIDE = "LEARNING_GUIDE"
    CODE_TUTORIAL = "CODE_TUTORIAL"
    COMPARISON_TABLE = "COMPARISON_TABLE"
    ROADMAP = "ROADMAP"
    RECOMMENDATIONS = "RECOMMENDATIONS"
    FACT_VERIFICATION = "FACT_VERIFICATION"
    TROUBLESHOOTING = "TROUBLESHOOTING"
    SAFETY_REFUSAL = "SAFETY_REFUSAL"


class AssistantTurn(BaseModel):
    role: str = Field(..., description="user | assistant")
    content: str
    intent: Optional[AssistantIntentEnum] = None


class AssistantChatRequest(BaseModel):
    message: str = Field(..., min_length=1, max_length=10000)
    conversationId: Optional[str] = Field(None, max_length=128)
    history: List[AssistantTurn] = Field(default_factory=list)
    mode: Optional[str] = Field(
        "auto",
        description="auto | verify | explain_simpler | more_detail",
    )


class AssistantChatResponse(BaseModel):
    conversationId: str
    intent: AssistantIntentEnum
    secondaryIntents: List[AssistantIntentEnum] = Field(default_factory=list)
    responseFormat: ResponseFormatEnum
    answer: str
    safetyNotice: Optional[str] = None
    followUpQuestions: List[str] = Field(default_factory=list)
    verification: Optional[Dict[str, Any]] = None
    citations: List[Dict[str, Any]] = Field(default_factory=list)
    requiresClarification: bool = False
    isUnsafe: bool = False
