import uuid

from backend.app.core.rate_limit import limiter
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.schemas.citation import CitationVerdictEnum, CitationVerifyRequest, CitationVerifyResponse
from backend.app.services.citation_service import CitationService
from backend.app.services.firestore_service import FirestoreService
from fastapi import APIRouter, Depends, Request, status

router = APIRouter()


@router.post(
    "/citations/verify",
    response_model=CitationVerifyResponse,
    status_code=status.HTTP_200_OK,
    summary="Verify Citation Against Claim",
)
@limiter.limit("30/minute")
async def verify_citation(
    payload: CitationVerifyRequest,
    request: Request,
    current_user: AuthenticatedUser = Depends(get_current_user),
) -> CitationVerifyResponse:
    """
    Evaluates a specific factual claim directly against a cited URL, DOI, or passage text.
    Uses SSRF-protected retrieval, multi-provider DOI resolution, and deterministic stance rules.
    """
    service = CitationService()
    res = await service.verify_citation(
        claim=payload.claim,
        citation=payload.citation,
        doi=payload.doi,
        url=payload.url,
        context=payload.context,
    )

    verif_id = str(uuid.uuid4())
    mapped_verdict = (
        "SUPPORTED"
        if res.verdict == CitationVerdictEnum.CITATION_SUPPORTS
        else (
            "PARTIALLY_SUPPORTED"
            if res.verdict == CitationVerdictEnum.CITATION_PARTIALLY_SUPPORTS
            else (
                "SOURCE_UNAVAILABLE"
                if res.verdict == CitationVerdictEnum.SOURCE_UNAVAILABLE
                else (
                    "CONTRADICTED"
                    if (res.detailedStatus == "CITATION_CONTRADICTS" or res.stance == "contradicts")
                    else "UNSUPPORTED"
                )
            )
        )
    )
    try:
        fs = FirestoreService.get_instance()
        fs.create_verification(
            {
                "id": verif_id,
                "ownerId": current_user.uid,
                "text": payload.claim,
                "title": res.sourceTitle or res.citation,
                "type": "citation",
                "status": "COMPLETED",
                "verdict": mapped_verdict,
                "confidenceScore": res.confidenceScore,
                "claimCount": 1,
                "supportedCount": 1 if mapped_verdict == "SUPPORTED" else 0,
                "contradictedCount": 1 if mapped_verdict == "CONTRADICTED" else 0,
                "unsupportedCount": 1 if mapped_verdict in ("PARTIALLY_SUPPORTED", "SOURCE_UNAVAILABLE", "UNSUPPORTED") else 0,
                "evidenceCoverage": 100.0 if mapped_verdict in ("SUPPORTED", "CONTRADICTED") else 0.0,
                "explanation": res.explanation,
                "saved": False,
            }
        )
        res.verificationId = verif_id
    except Exception:
        pass

    return res
