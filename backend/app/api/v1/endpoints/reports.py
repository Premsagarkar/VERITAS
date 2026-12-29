from backend.app.core.database import get_db
from backend.app.core.exceptions import NotFoundException
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.services.audit_service import AuditService
from backend.app.services.firestore_service import FirestoreService
from backend.app.services.report_generator import ReportGenerator
from fastapi import APIRouter, Depends, Request, Response
from fastapi.encoders import jsonable_encoder
from fastapi.responses import JSONResponse
from sqlalchemy.orm import Session

router = APIRouter()


@router.get(
    "/reports/{verification_id}/pdf",
    summary="Export Verification Report as PDF",
)
async def export_report_pdf(
    verification_id: str,
    request: Request,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Generates and downloads a multi-page PDF verification report."""
    firestore_service = FirestoreService.get_instance()
    verif = firestore_service.get_verification(verification_id, owner_id=current_user.uid)
    if not verif:
        raise NotFoundException("Verification not found or access denied.")

    claims = firestore_service.list_claims(verification_id, owner_id=current_user.uid)
    sources_data, _, _, _ = firestore_service.list_sources(
        verification_id, owner_id=current_user.uid, limit=100
    )

    pdf_bytes = ReportGenerator.generate_pdf(verif, claims, sources_data)

    # Log Audit Event
    client_ip = request.client.host if request.client else None
    user_agent = request.headers.get("user-agent")
    audit_service = AuditService(db)
    audit_service.log_event(
        user_id=current_user.uid,
        action="REPORT_EXPORTED",
        resource_type="verification_report",
        resource_id=verification_id,
        ip_address=client_ip,
        user_agent=user_agent,
        metadata={"format": "pdf", "claims_count": len(claims)},
    )

    filename = f"veritas_report_{verification_id[:8]}.pdf"
    return Response(
        content=pdf_bytes,
        media_type="application/pdf",
        headers={
            "Content-Disposition": f'attachment; filename="{filename}"',
            "Content-Type": "application/pdf",
        },
    )


@router.get(
    "/reports/{verification_id}/json",
    summary="Export Verification Report as JSON",
)
async def export_report_json(
    verification_id: str,
    request: Request,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Exports structured verification report as JSON."""
    firestore_service = FirestoreService.get_instance()
    verif = firestore_service.get_verification(verification_id, owner_id=current_user.uid)
    if not verif:
        raise NotFoundException("Verification not found or access denied.")

    claims = firestore_service.list_claims(verification_id, owner_id=current_user.uid)
    sources_data, _, _, _ = firestore_service.list_sources(
        verification_id, owner_id=current_user.uid, limit=100
    )

    json_payload = ReportGenerator.generate_json(verif, claims, sources_data)

    # Log Audit Event
    client_ip = request.client.host if request.client else None
    user_agent = request.headers.get("user-agent")
    audit_service = AuditService(db)
    audit_service.log_event(
        user_id=current_user.uid,
        action="REPORT_EXPORTED",
        resource_type="verification_report",
        resource_id=verification_id,
        ip_address=client_ip,
        user_agent=user_agent,
        metadata={"format": "json"},
    )

    return JSONResponse(content=jsonable_encoder(json_payload))


@router.get(
    "/reports/{verification_id}/csv",
    summary="Export Verification Report as CSV",
)
async def export_report_csv(
    verification_id: str,
    request: Request,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Exports verification claims and sources as safe CSV."""
    firestore_service = FirestoreService.get_instance()
    verif = firestore_service.get_verification(verification_id, owner_id=current_user.uid)
    if not verif:
        raise NotFoundException("Verification not found or access denied.")

    claims = firestore_service.list_claims(verification_id, owner_id=current_user.uid)
    sources_data, _, _, _ = firestore_service.list_sources(
        verification_id, owner_id=current_user.uid, limit=100
    )

    csv_data = ReportGenerator.generate_csv(verif, claims, sources_data)

    # Log Audit Event
    client_ip = request.client.host if request.client else None
    user_agent = request.headers.get("user-agent")
    audit_service = AuditService(db)
    audit_service.log_event(
        user_id=current_user.uid,
        action="REPORT_EXPORTED",
        resource_type="verification_report",
        resource_id=verification_id,
        ip_address=client_ip,
        user_agent=user_agent,
        metadata={"format": "csv"},
    )

    filename = f"veritas_report_{verification_id[:8]}.csv"
    return Response(
        content=csv_data,
        media_type="text/csv",
        headers={
            "Content-Disposition": f'attachment; filename="{filename}"',
            "Content-Type": "text/csv; charset=utf-8",
        },
    )
