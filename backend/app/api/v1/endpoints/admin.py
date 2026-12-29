from typing import List
from fastapi import APIRouter, Depends, Request
from sqlalchemy.orm import Session

from backend.app.core.database import get_db
from backend.app.core.security import AuthenticatedUser, get_current_admin_user
from backend.app.schemas.admin import AdminMetricsResponse, FailedJobSummary
from backend.app.services.admin_service import AdminService
from backend.app.services.audit_service import AuditService

router = APIRouter()


@router.get(
    "/admin/metrics",
    response_model=AdminMetricsResponse,
    summary="Get System Operational & Performance Metrics",
)
async def get_admin_metrics(
    request: Request,
    current_admin: AuthenticatedUser = Depends(get_current_admin_user),
    db: Session = Depends(get_db),
) -> AdminMetricsResponse:
    """
    Computes system-wide operational metrics:
    - User count
    - Jobs categorized by status
    - Total claims processed
    - System errors count
    - Average latency & stage durations
    - API usage and cost per provider
    - Sanitized failed jobs list (NEVER exposes user content)
    - Storage record metrics
    """
    admin_service = AdminService(db)
    metrics = admin_service.get_system_metrics()

    # Audit log admin access
    audit_service = AuditService(db)
    client_ip = request.client.host if request.client else None
    audit_service.log_event(
        user_id=current_admin.uid,
        action="ADMIN_VIEW_METRICS",
        resource_type="system",
        resource_id="metrics",
        ip_address=client_ip,
        metadata={"email": current_admin.email},
    )

    return metrics


@router.get(
    "/admin/failed-jobs",
    response_model=List[FailedJobSummary],
    summary="Get Operational Failed Jobs",
)
async def get_failed_jobs(
    current_admin: AuthenticatedUser = Depends(get_current_admin_user),
    db: Session = Depends(get_db),
) -> List[FailedJobSummary]:
    """
    Returns list of recently failed jobs with sanitized error categories and messages.
    User original text and claims are strictly omitted to safeguard privacy.
    """
    admin_service = AdminService(db)
    metrics = admin_service.get_system_metrics()
    return metrics.failedJobs
