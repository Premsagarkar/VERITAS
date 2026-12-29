from enum import Enum
from typing import List, Optional
from pydantic import BaseModel, Field, model_validator


class CitationVerdictEnum(str, Enum):
    CITATION_SUPPORTS = "CITATION_SUPPORTS"
    CITATION_PARTIALLY_SUPPORTS = "CITATION_PARTIALLY_SUPPORTS"
    CITATION_DOES_NOT_SUPPORT = "CITATION_DOES_NOT_SUPPORT"
    SOURCE_UNAVAILABLE = "SOURCE_UNAVAILABLE"


class CitationVerifyRequest(BaseModel):
    claim: str = Field(..., min_length=5, max_length=5000, description="The factual claim to verify")
    citation: Optional[str] = Field(None, max_length=5000, description="URL, DOI, or raw cited passage text")
    doi: Optional[str] = Field(None, max_length=500, description="Optional explicit DOI identifier")
    url: Optional[str] = Field(None, max_length=2000, description="Optional explicit source URL")
    context: Optional[str] = Field(None, max_length=2000, description="Optional surrounding context")

    @model_validator(mode="after")
    def validate_citation_inputs(self) -> "CitationVerifyRequest":
        has_cit = bool(self.citation and len(self.citation.strip()) >= 2)
        has_doi = bool(self.doi and len(self.doi.strip()) >= 3)
        has_url = bool(self.url and len(self.url.strip()) >= 4)
        if not (has_cit or has_doi or has_url):
            raise ValueError("Provide at least one of 'citation', 'doi', or 'url'.")
        return self


class CitationVerifyResponse(BaseModel):
    verdict: CitationVerdictEnum
    confidenceScore: float
    claim: str
    citation: str
    resolvedSourceUrl: Optional[str] = None
    sourceTitle: Optional[str] = None
    sourceAuthors: List[str] = Field(default_factory=list)
    publishedDate: Optional[str] = None
    journal: Optional[str] = None
    resolvedDoi: Optional[str] = None
    canonicalUrl: Optional[str] = None
    domain: Optional[str] = None
    accessStatus: str = "OPEN"  # OPEN | PAYWALLED | JS_REQUIRED | BOT_CHALLENGE | AUTHENTICATION_REQUIRED | METADATA_ONLY | PENDING | UNAVAILABLE
    detailedStatus: str = "CITATION_DOES_NOT_SUPPORT"  # SOURCE_OPEN | SOURCE_UNAVAILABLE | SOURCE_PENDING | RESOURCE_NOT_FOUND | RATE_LIMITED | DNS_RESOLUTION_FAILED | SSRF_BLOCKED | ACCESS_DENIED | BOT_CHALLENGE | AUTHENTICATION_REQUIRED | PAYWALLED | TIMEOUT | DOI_NOT_FOUND | METADATA_ONLY | PDF_EXTRACTION_FAILED | CONTENT_EXTRACTION_FAILED | INSUFFICIENT_EVIDENCE | CITATION_SUPPORTS | CITATION_CONTRADICTS | CITATION_DOES_NOT_SUPPORT
    metadataMismatch: bool = False
    retrievedPassages: List[str] = Field(default_factory=list)
    extractedQuote: Optional[str] = None
    quoteValid: bool = True
    explanation: str
    stance: str
    sourceType: str = "Citation / Source"
    isSsrfBlocked: bool = False
    limitations: Optional[str] = None
    verificationId: Optional[str] = None
