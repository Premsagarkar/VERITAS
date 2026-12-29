import asyncio
import uuid
from typing import Optional

from backend.app.core.database import get_db
from backend.app.core.exceptions import NotFoundException
from backend.app.core.rate_limit import limiter
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.repositories.job_repository import JobRepository
from backend.app.schemas.verification import (
    ClaimListResponse,
    ClaimResponse,
    SourceListResponse,
    SourceResponse,
    VerificationCreateRequest,
    VerificationCreateResponse,
    VerificationDetailResponse,
    VerificationListResponse,
    VerificationSaveResponse,
)
from backend.app.services.audit_service import AuditService
from backend.app.services.firestore_service import FirestoreService
from backend.app.services.verification_worker import run_verification_job
from fastapi import APIRouter, BackgroundTasks, Depends, Query, Request, status
from sqlalchemy.orm import Session

router = APIRouter()


@router.post(
    "/verifications",
    response_model=VerificationCreateResponse,
    status_code=status.HTTP_202_ACCEPTED,
    summary="Submit Text for Verification",
)
@limiter.limit("20/minute")
async def create_verification(
    payload: VerificationCreateRequest,
    background_tasks: BackgroundTasks,
    request: Request,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> VerificationCreateResponse:
    """
    Submits text for claim-by-claim verification.
    Creates a job in PostgreSQL & Firestore, and kicks off asynchronous processing.
    """
    verification_id = str(uuid.uuid4())
    job_id = str(uuid.uuid4())
    firestore_service = FirestoreService.get_instance()
    job_repo = JobRepository(db)

    # 1. Create PostgreSQL Job record
    job_repo.create_job(
        user_id=current_user.uid,
        text=payload.text,
        status="QUEUED",
        verification_id=verification_id,
        stage="PREPARING",
        stage_message="Verification queued",
        progress=0.0,
    )

    # 2. Create Firestore Job mirror document (non-blocking with timeout)
    try:
        await asyncio.wait_for(
            asyncio.to_thread(
                firestore_service.create_job,
                {
                    "jobId": job_id,
                    "verificationId": verification_id,
                    "ownerId": current_user.uid,
                    "status": "QUEUED",
                    "stage": "PREPARING",
                    "stageMessage": "Verification queued",
                    "progress": 0.0,
                    "claimsCount": 0,
                },
            ),
            timeout=3.0,
        )
    except Exception:
        pass

    # 3. Create initial Firestore Verification document (non-blocking with timeout)
    generated_title = payload.title or (
        payload.text[:60] + "..." if len(payload.text) > 60 else payload.text
    )
    try:
        await asyncio.wait_for(
            asyncio.to_thread(
                firestore_service.create_verification,
                {
                    "id": verification_id,
                    "ownerId": current_user.uid,
                    "text": payload.text,
                    "title": generated_title,
                    "status": "QUEUED",
                    "claimCount": 0,
                    "supportedCount": 0,
                    "contradictedCount": 0,
                    "unsupportedCount": 0,
                    "evidenceCoverage": 0.0,
                    "conflict": False,
                    "temporal": False,
                    "saved": False,
                },
            ),
            timeout=3.0,
        )
    except Exception:
        pass

    # 4. Log Audit Event
    client_ip = request.client.host if request.client else None
    user_agent = request.headers.get("user-agent")
    audit_service = AuditService(db)
    audit_service.log_event(
        user_id=current_user.uid,
        action="VERIFICATION_CREATED",
        resource_type="verification",
        resource_id=verification_id,
        ip_address=client_ip,
        user_agent=user_agent,
        metadata={"job_id": job_id, "text_length": len(payload.text)},
    )

    # 5. Queue Background Worker
    background_tasks.add_task(
        run_verification_job,
        job_id=job_id,
        verification_id=verification_id,
        user_id=current_user.uid,
        text=payload.text,
        title=payload.title,
        context=payload.context,
    )

    return VerificationCreateResponse(
        verificationId=verification_id,
        jobId=job_id,
    )


@router.get(
    "/verifications",
    response_model=VerificationListResponse,
    summary="List Verifications (Search & Cursor Pagination)",
)
async def list_verifications(
    limit: int = Query(20, ge=1, le=100),
    cursor: Optional[str] = None,
    q: Optional[str] = None,
    verdict: Optional[str] = None,
    type: Optional[str] = None,
    status: Optional[str] = None,
    from_date: Optional[str] = Query(None, alias="from"),
    to_date: Optional[str] = Query(None, alias="to"),
    current_user: AuthenticatedUser = Depends(get_current_user),
) -> VerificationListResponse:
    """Lists verifications belonging strictly to current authenticated user."""
    firestore_service = FirestoreService.get_instance()
    items, next_cursor, has_more, total = firestore_service.list_verifications(
        owner_id=current_user.uid,
        limit=limit,
        cursor=cursor,
        q=q,
        verdict=verdict,
        type=type,
        status=status,
        from_date=from_date,
        to_date=to_date,
        saved_only=False,
    )
    return VerificationListResponse(
        items=[VerificationDetailResponse(**item) for item in items],
        nextCursor=next_cursor,
        hasMore=has_more,
        total=total,
    )


@router.get(
    "/saved",
    response_model=VerificationListResponse,
    summary="List Saved/Bookmarked Verifications",
)
async def list_saved_verifications(
    limit: int = Query(20, ge=1, le=100),
    cursor: Optional[str] = None,
    current_user: AuthenticatedUser = Depends(get_current_user),
) -> VerificationListResponse:
    """Lists saved/bookmarked verifications for the authenticated user."""
    firestore_service = FirestoreService.get_instance()
    items, next_cursor, has_more, total = firestore_service.list_verifications(
        owner_id=current_user.uid,
        limit=limit,
        cursor=cursor,
        saved_only=True,
    )
    return VerificationListResponse(
        items=[VerificationDetailResponse(**item) for item in items],
        nextCursor=next_cursor,
        hasMore=has_more,
        total=total,
    )


@router.get(
    "/verifications/{verification_id}",
    response_model=VerificationDetailResponse,
    summary="Get Verification Detail",
)
async def get_verification_detail(
    verification_id: str,
    current_user: AuthenticatedUser = Depends(get_current_user),
) -> VerificationDetailResponse:
    """Fetches complete verification detail including claims and sources."""
    firestore_service = FirestoreService.get_instance()
    verif = firestore_service.get_verification(verification_id, owner_id=current_user.uid)
    if not verif:
        raise NotFoundException("Verification not found.")

    claims_data = firestore_service.list_claims(verification_id, owner_id=current_user.uid)
    sources_data, _, _, _ = firestore_service.list_sources(verification_id, owner_id=current_user.uid, limit=100)

    verif["claims"] = claims_data
    verif["sources"] = sources_data
    return VerificationDetailResponse(**verif)


@router.delete(
    "/verifications/{verification_id}",
    summary="Delete Verification Permanently",
)
async def delete_verification(
    verification_id: str,
    request: Request,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Cascading deletion of verification document, claims, and sources subcollections."""
    firestore_service = FirestoreService.get_instance()
    deleted = firestore_service.delete_verification(verification_id, owner_id=current_user.uid)
    if not deleted:
        raise NotFoundException("Verification not found.")

    # Clean up DB job record if exists
    job_repo = JobRepository(db)
    job = job_repo.get_by_verification_id(current_user.uid, verification_id)
    if job:
        job_repo.delete(job)

    # Log Audit Event
    client_ip = request.client.host if request.client else None
    user_agent = request.headers.get("user-agent")
    audit_service = AuditService(db)
    audit_service.log_event(
        user_id=current_user.uid,
        action="VERIFICATION_DELETED",
        resource_type="verification",
        resource_id=verification_id,
        ip_address=client_ip,
        user_agent=user_agent,
    )

    return {"success": True, "id": verification_id}


@router.get(
    "/verifications/{verification_id}/claims",
    response_model=ClaimListResponse,
    summary="List Claims for Verification",
)
async def get_verification_claims(
    verification_id: str,
    current_user: AuthenticatedUser = Depends(get_current_user),
) -> ClaimListResponse:
    """Lists all claims in the claims subcollection for a verification."""
    firestore_service = FirestoreService.get_instance()
    verif = firestore_service.get_verification(verification_id, owner_id=current_user.uid)
    if not verif:
        raise NotFoundException("Verification not found.")

    claims = firestore_service.list_claims(verification_id, owner_id=current_user.uid)
    return ClaimListResponse(
        items=[ClaimResponse(**c) for c in claims],
        total=len(claims),
    )


@router.get(
    "/verifications/{verification_id}/sources",
    response_model=SourceListResponse,
    summary="List Sources for Verification (Paginated)",
)
async def get_verification_sources(
    verification_id: str,
    limit: int = Query(10, ge=1, le=50),
    cursor: Optional[str] = None,
    current_user: AuthenticatedUser = Depends(get_current_user),
) -> SourceListResponse:
    """Lists sources in the sources subcollection with pagination."""
    firestore_service = FirestoreService.get_instance()
    verif = firestore_service.get_verification(verification_id, owner_id=current_user.uid)
    if not verif:
        raise NotFoundException("Verification not found.")

    sources, next_cursor, has_more, total = firestore_service.list_sources(
        verification_id,
        owner_id=current_user.uid,
        limit=limit,
        cursor=cursor,
    )
    return SourceListResponse(
        items=[SourceResponse(**s) for s in sources],
        nextCursor=next_cursor,
        hasMore=has_more,
        total=total,
    )


@router.post(
    "/verifications/{verification_id}/save",
    response_model=VerificationSaveResponse,
    summary="Save/Bookmark Verification",
)
async def save_verification(
    verification_id: str,
    current_user: AuthenticatedUser = Depends(get_current_user),
) -> VerificationSaveResponse:
    """Bookmarks a verification for quick access."""
    firestore_service = FirestoreService.get_instance()
    saved = firestore_service.set_saved(verification_id, owner_id=current_user.uid, saved=True)
    if not saved:
        raise NotFoundException("Verification not found.")

    return VerificationSaveResponse(saved=True, verificationId=verification_id)


@router.delete(
    "/verifications/{verification_id}/save",
    response_model=VerificationSaveResponse,
    summary="Remove Verification from Saved/Bookmarks",
)
async def unsave_verification(
    verification_id: str,
    current_user: AuthenticatedUser = Depends(get_current_user),
) -> VerificationSaveResponse:
    """Removes a verification from bookmarks."""
    firestore_service = FirestoreService.get_instance()
    unsaved = firestore_service.set_saved(verification_id, owner_id=current_user.uid, saved=False)
    if not unsaved:
        raise NotFoundException("Verification not found.")

    return VerificationSaveResponse(saved=False, verificationId=verification_id)
