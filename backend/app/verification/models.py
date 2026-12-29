from datetime import datetime
from enum import Enum
from typing import Dict, List, Optional

from pydantic import BaseModel, Field


class StanceEnum(str, Enum):
    SUPPORTS = "supports"
    CONTRADICTS = "contradicts"
    NEUTRAL = "neutral"


class VerdictEnum(str, Enum):
    SUPPORTED = "SUPPORTED"
    CONTRADICTED = "CONTRADICTED"
    UNSUPPORTED = "UNSUPPORTED"
    RATE_LIMITED = "RATE_LIMITED"


class ProcessedInput(BaseModel):
    raw_text: str
    normalized_text: str
    language: str = Field(default="en", description="ISO 639-1 language code")
    char_count: int
    word_count: int


class ExtractedClaim(BaseModel):
    id: str = Field(..., description="Unique claim identifier, e.g. CLM-001")
    original_claim: str = Field(..., description="Exact atomic claim from source text")
    rewritten_claim: Optional[str] = Field(None, description="De-contextualized, self-contained claim")
    start_offset: int = Field(..., description="Start character offset in normalized text")
    end_offset: int = Field(..., description="End character offset in normalized text")
    checkable: bool = Field(default=True, description="Whether claim contains verifiable factual assertions")
    category: Optional[str] = Field(None, description="Domain/category of claim, e.g. scientific, historical, statistical")
    claim_type: str = Field(
        default="factual",
        description="Statement classification: established_fact, attributed_fact, historical, quantitative, scientific, prediction, hypothesis, opinion, recommendation, question, definition, non_verifiable",
    )
    resolution_notes: Optional[str] = Field(None, description="Entity resolution and disambiguation notes")
    duplicate_count: int = Field(default=0, description="Number of semantic duplicate mentions merged into this claim")
    duplicate_locations: List[str] = Field(default_factory=list, description="Traceable spans/offsets of merged duplicate mentions")


class EntityResolutionResult(BaseModel):
    claim_id: str
    original_claim: str
    rewritten_claim: str
    resolved_entities: List[Dict[str, str]] = Field(default_factory=list)
    resolution_notes: str = ""


class EvidenceItem(BaseModel):
    id: str = Field(..., description="Unique evidence passage ID")
    claim_id: str = Field(..., description="Associated claim ID")
    source_url: Optional[str] = None
    source_domain: Optional[str] = None
    source_title: Optional[str] = None
    source_type: Optional[str] = None
    source_quality: float = Field(default=0.8, ge=0.0, le=1.0, description="Domain authority and source reliability score")
    directness: float = Field(default=0.9, ge=0.0, le=1.0, description="How directly passage addresses the claim")
    published_date: Optional[datetime] = Field(None, description="Publication timestamp for recency calculation")
    passage_text: str = Field(..., description="Relevant excerpt extracted from retrieved source")
    verbatim_quote: str = Field(default="", description="Exact verbatim quote validated against passage_text")
    stance: StanceEnum = Field(..., description="Stance of this passage toward the claim")
    explanation: Optional[str] = Field(None, description="Brief justification for assigned stance")


class ConfidenceBreakdown(BaseModel):
    evidence_strength: float = Field(..., ge=0.0, le=1.0)
    source_authority: float = Field(..., ge=0.0, le=1.0)
    consensus_agreement: float = Field(..., ge=0.0, le=1.0)
    directness: float = Field(..., ge=0.0, le=1.0)
    recency: float = Field(..., ge=0.0, le=1.0)
    conflict_penalty: float = Field(..., ge=0.0, le=1.0)
    final_score: float = Field(..., ge=0.0, le=1.0)


class VerdictResult(BaseModel):
    claim_id: str
    verdict: VerdictEnum
    support_score: float = Field(..., ge=0.0, le=1.0)
    contradiction_score: float = Field(..., ge=0.0, le=1.0)
    margin: float
    reason: str
    confidence: float = Field(..., ge=0.0, le=1.0)
    breakdown: ConfidenceBreakdown
