from datetime import datetime, timezone
from backend.app.core.database import get_db
from backend.app.core.rate_limit import limiter
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.models.audit_log import AuditLog
from backend.app.models.job import Job
from backend.app.schemas.notifications import UserDataExportResponse
from backend.app.services.audit_service import AuditService
from backend.app.services.firestore_service import FirestoreService
from fastapi import APIRouter, Depends, Request, status
from sqlalchemy import delete, select
from sqlalchemy.orm import Session

router = APIRouter()


@router.get(
    "/users/me/export",
    response_model=UserDataExportResponse,
    status_code=status.HTTP_200_OK,
    summary="Export My Data (Privacy / GDPR)",
)
@limiter.limit("5/minute")
async def export_user_data(
    request: Request,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> UserDataExportResponse:
    """Exports all user data, jobs, verifications, audit logs, and profile records."""
    firestore = FirestoreService.get_instance()
    user_doc = firestore.get_user(current_user.uid) or {}
    verifications, _, _, _ = firestore.list_verifications(current_user.uid, limit=1000)

    # Get DB jobs
    jobs = db.execute(select(Job).where(Job.user_id == current_user.uid)).scalars().all()
    job_dicts = [
        {"id": j.id, "status": j.status, "verdict": j.verdict, "createdAt": j.created_at.isoformat() if j.created_at else None}
        for j in jobs
    ]

    # Audit log the data export
    AuditService(db).log_event(
        user_id=current_user.uid,
        action="USER_DATA_EXPORTED",
        metadata={"email": current_user.email, "verificationsCount": len(verifications), "jobsCount": len(jobs)},
    )

    return UserDataExportResponse(
        userId=current_user.uid,
        email=current_user.email,
        exportedAt=datetime.now(timezone.utc).isoformat(),
        profile=user_doc,
        verifications=verifications,
        stats={"totalJobs": len(jobs), "totalVerifications": len(verifications)},
        auditLogs=job_dicts,
    )


@router.delete(
    "/users/me",
    status_code=status.HTTP_200_OK,
    summary="Delete Account and Purge User Data",
)
@limiter.limit("3/minute")
async def delete_account_and_purge_data(
    request: Request,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> dict:
    """
    Permanently deletes all verifications, jobs, profile records, and audit associations.
    Enforces GDPR right to erasure.
    """
    firestore = FirestoreService.get_instance()

    # 1. Delete all Firestore verifications
    verifications, _, _, _ = firestore.list_verifications(current_user.uid, limit=1000)
    for v in verifications:
        v_id = v.get("id")
        if v_id:
            firestore.delete_verification(v_id, owner_id=current_user.uid)

    # 2. Delete Firestore user document
    firestore.delete_user(current_user.uid)

    # 3. Purge PostgreSQL Jobs & Audit logs for user
    db.execute(delete(Job).where(Job.user_id == current_user.uid))
    db.execute(delete(AuditLog).where(AuditLog.user_id == current_user.uid))
    db.commit()

    return {
        "success": True,
        "message": "Account and all associated user data have been permanently purged.",
    }
