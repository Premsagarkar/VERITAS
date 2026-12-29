from datetime import datetime
from typing import Any, Dict, List, Optional, Union

from pydantic import BaseModel, Field, field_serializer


class VerificationCreateRequest(BaseModel):
    text: str = Field(..., min_length=10, max_length=25000, description="Text/claims/AI-response to verify")
    title: Optional[str] = Field(None, max_length=200, description="Optional title or headline")
    context: Optional[str] = Field(None, max_length=5000, description="Optional surrounding document/article context")


class VerificationCreateResponse(BaseModel):
    verificationId: str
    jobId: str


class VerificationSaveResponse(BaseModel):
    verificationId: str
    saved: bool


class JobStatusResponse(BaseModel):
    jobId: str
    status: str
    stage: Optional[str] = None
    stageMessage: Optional[str] = None
    progress: float = 0.0
    error: Optional[str] = None
    createdAt: Optional[Union[str, datetime]] = None
    updatedAt: Optional[Union[str, datetime]] = None


class ClaimResponse(BaseModel):
    id: str
    verificationId: str
    ownerId: str
    originalClaim: str
    resolvedClaim: str
    verdict: str
    confidenceScore: float
    supportingSourcesCount: int = 0
    contradictingSourcesCount: int = 0
    neutralSourcesCount: int = 0
    supportingPassages: List[Dict[str, Any]] = Field(default_factory=list)
    contradictingPassages: List[Dict[str, Any]] = Field(default_factory=list)
    conflict: Optional[Dict[str, Any]] = None
    temporal: Optional[Dict[str, Any]] = None
    explanation: Optional[str] = None
    pageNumber: Optional[int] = None
    paragraphIndex: Optional[int] = None
    citationMarkers: List[str] = Field(default_factory=list)
    citationStatus: Optional[str] = None
    sourceAvailability: Optional[str] = None
    citationSourceUrl: Optional[str] = None
    createdAt: Optional[Union[str, datetime]] = None

    @field_serializer("createdAt", when_used="json")
    def serialize_created_at(self, v: Optional[Union[str, datetime]]) -> Optional[str]:
        if isinstance(v, datetime):
            return v.isoformat()
        return v


class SourceResponse(BaseModel):
    id: str
    verificationId: str
    ownerId: str
    sourceName: str
    title: str
    url: str
    publishedDate: Optional[Union[str, datetime]] = None
    provider: str
    sourceType: str = "General Web / Other"
    authorityScore: float = 0.5
    qualityScore: float = 0.5
    reliabilityRationale: Optional[str] = None
    stances: List[Dict[str, Any]] = Field(default_factory=list)
    createdAt: Optional[Union[str, datetime]] = None

    @field_serializer("publishedDate", "createdAt", when_used="json")
    def serialize_dt(self, v: Optional[Union[str, datetime]]) -> Optional[str]:
        if isinstance(v, datetime):
            return v.isoformat()
        return v


class VerificationDetailResponse(BaseModel):
    id: str
    ownerId: str
    text: str
    title: Optional[str] = None
    status: str
    verdict: Optional[str] = None
    confidenceScore: Optional[float] = None
    claimCount: int = 0
    supportedCount: int = 0
    contradictedCount: int = 0
    unsupportedCount: int = 0
    rateLimitedCount: int = 0
    evidenceCoverage: float = 0.0
    explanation: Optional[str] = None
    conflict: bool = False
    conflictCount: int = 0
    temporal: bool = False
    temporalCount: int = 0
    saved: bool = False
    documentSummary: Optional[Dict[str, Any]] = None
    claims: Optional[List[ClaimResponse]] = None
    sources: Optional[List[SourceResponse]] = None
    createdAt: Union[str, datetime]
    updatedAt: Union[str, datetime]

    @field_serializer("createdAt", "updatedAt", when_used="json")
    def serialize_dt(self, v: Union[str, datetime]) -> str:
        if isinstance(v, datetime):
            return v.isoformat()
        return str(v)


class VerificationListResponse(BaseModel):
    items: List[VerificationDetailResponse]
    nextCursor: Optional[str] = None
    hasMore: bool = False
    total: int = 0


class ClaimListResponse(BaseModel):
    items: List[ClaimResponse]
    total: int = 0


class SourceListResponse(BaseModel):
    items: List[SourceResponse]
    nextCursor: Optional[str] = None
    hasMore: bool = False
    total: int = 0
