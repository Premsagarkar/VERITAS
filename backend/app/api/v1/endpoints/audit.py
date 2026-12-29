from typing import Any, Dict, List, Optional

from backend.app.core.database import get_db
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.schemas.audit import AuditLogCreate, AuditLogResponse
from backend.app.services.audit_service import AuditService
from fastapi import APIRouter, Depends, Query, Request
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

router = APIRouter()


class PublicAuditLogCreate(BaseModel):
    event: str = Field(..., description="Public event name e.g. password_reset_requested")
    metadata: Optional[Dict[str, Any]] = Field(None, description="Sanitized metadata")


@router.post("/audit/public", response_model=AuditLogResponse, summary="Record Public Client Audit Event")
async def record_public_audit_event(
    payload: PublicAuditLogCreate,
    request: Request,
    db: Session = Depends(get_db),
) -> AuditLogResponse:
    """Logs a public unauthenticated event like password_reset_requested."""
    service = AuditService(db)
    client_ip = request.client.host if request.client else None
    user_agent = request.headers.get("user-agent")

    log_entry = service.log_event(
        user_id="anonymous",
        action=payload.event.upper(),
        resource_type="auth",
        ip_address=client_ip,
        user_agent=user_agent,
        metadata=payload.metadata,
    )
    return AuditLogResponse.model_validate(log_entry)


@router.post("/audit", response_model=AuditLogResponse, summary="Record Client Audit Event")
async def record_audit_event(
    payload: AuditLogCreate,
    request: Request,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> AuditLogResponse:
    """Logs an audit event originating from client actions (e.g. login, logout, report export)."""
    service = AuditService(db)
    client_ip = request.client.host if request.client else None
    user_agent = request.headers.get("user-agent")

    log_entry = service.log_event(
        user_id=current_user.uid,
        action=payload.action,
        resource_type=payload.resource_type,
        resource_id=payload.resource_id,
        ip_address=client_ip,
        user_agent=user_agent,
        metadata=payload.metadata,
    )
    return AuditLogResponse.model_validate(log_entry)


@router.get("/audit", response_model=List[AuditLogResponse], summary="List User Audit Logs")
async def list_audit_logs(
    limit: int = Query(50, ge=1, le=100),
    offset: int = Query(0, ge=0),
    action: Optional[str] = Query(None, description="Filter by action name"),
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> List[AuditLogResponse]:
    """Lists audit logs for the authenticated user."""
    service = AuditService(db)
    logs = service.get_user_logs(
        user_id=current_user.uid,
        limit=limit,
        offset=offset,
        action=action,
    )
    return [AuditLogResponse.model_validate(entry) for entry in logs]
