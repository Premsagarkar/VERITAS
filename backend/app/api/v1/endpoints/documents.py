import uuid
from typing import Optional

from backend.app.core.database import get_db
from backend.app.core.exceptions import ValidationException
from backend.app.core.rate_limit import limiter
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.repositories.job_repository import JobRepository
from backend.app.schemas.documents import ScreenshotOcrResponse
from backend.app.schemas.verification import VerificationCreateResponse
from backend.app.services.audit_service import AuditService
from backend.app.services.document_processor import DocumentProcessor
from backend.app.services.firestore_service import FirestoreService
from backend.app.services.verification_worker import run_verification_job
from fastapi import APIRouter, BackgroundTasks, Depends, File, Form, Request, UploadFile, status
from sqlalchemy.orm import Session

router = APIRouter()


@router.post(
    "/documents",
    response_model=VerificationCreateResponse,
    status_code=status.HTTP_202_ACCEPTED,
    summary="Upload Document for Verification (PDF, DOCX, TXT)",
)
@limiter.limit("15/minute")
async def upload_and_verify_document(
    request: Request,
    background_tasks: BackgroundTasks,
    file: UploadFile = File(..., description="PDF, DOCX, or TXT document"),
    title: Optional[str] = Form(None, description="Optional document title"),
    context: Optional[str] = Form(None, description="Optional user domain context"),
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> VerificationCreateResponse:
    """
    Uploads and extracts text from a PDF, DOCX, or TXT file, then initiates
    an asynchronous claim verification pipeline.
    """
    if not file.filename:
        raise ValidationException("A filename is required for document uploads.")

    content = await file.read()
    structured_doc = DocumentProcessor.extract_structured_document(file.filename, content)
    extracted_text, doc_type = structured_doc.full_text, structured_doc.doc_type

    if len(extracted_text) < 10:
        raise ValidationException("Extracted text is too short (minimum 10 characters required for verification).")

    verification_id = str(uuid.uuid4())
    job_id = str(uuid.uuid4())
    firestore_service = FirestoreService.get_instance()
    job_repo = JobRepository(db)

    doc_title = title or file.filename

    # 1. Create PostgreSQL Job
    job_repo.create_job(
        user_id=current_user.uid,
        text=extracted_text,
        status="QUEUED",
        verification_id=verification_id,
        stage="PREPARING",
        stage_message=f"Document '{doc_title}' queued for processing",
        progress=0.0,
    )

    # 2. Create Firestore Job mirror
    firestore_service.create_job(
        {
            "jobId": job_id,
            "verificationId": verification_id,
            "ownerId": current_user.uid,
            "status": "QUEUED",
            "stage": "PREPARING",
            "stageMessage": f"Document '{doc_title}' queued for processing",
            "progress": 0.0,
            "claimsCount": 0,
        }
    )

    # 3. Create Firestore Verification Document
    firestore_service.create_verification(
        {
            "id": verification_id,
            "ownerId": current_user.uid,
            "text": extracted_text,
            "title": doc_title,
            "type": doc_type,
            "status": "QUEUED",
            "claimCount": 0,
            "supportedCount": 0,
            "contradictedCount": 0,
            "unsupportedCount": 0,
            "evidenceCoverage": 0.0,
            "conflict": False,
            "temporal": False,
            "saved": False,
        }
    )

    # 4. Audit Log
    client_ip = request.client.host if request.client else None
    user_agent = request.headers.get("user-agent")
    audit_service = AuditService(db)
    audit_service.log_event(
        user_id=current_user.uid,
        action="DOCUMENT_VERIFICATION_CREATED",
        resource_type="document",
        resource_id=verification_id,
        ip_address=client_ip,
        user_agent=user_agent,
        metadata={"filename": file.filename, "size_bytes": len(content), "doc_type": doc_type},
    )

    # 5. Background Verification Job (exclude bibliography entries from claim extraction)
    claim_text = structured_doc.claim_extraction_text or extracted_text
    background_tasks.add_task(
        run_verification_job,
        job_id=job_id,
        verification_id=verification_id,
        user_id=current_user.uid,
        text=claim_text,
        title=doc_title,
        context=context,
        structured_document=structured_doc,
    )

    return VerificationCreateResponse(
        verificationId=verification_id,
        jobId=job_id,
    )


@router.post(
    "/screenshots/ocr",
    response_model=ScreenshotOcrResponse,
    summary="OCR Screenshot / Image Text Extraction",
)
@limiter.limit("20/minute")
async def extract_screenshot_ocr(
    request: Request,
    file: UploadFile = File(..., description="PNG, JPG, JPEG, or WEBP image"),
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ScreenshotOcrResponse:
    """
    Extracts text from uploaded screenshot or photo via Optical Character Recognition (OCR).
    Returns extracted text for client review and editing before verification.
    """
    if not file.filename:
        raise ValidationException("A filename is required for image uploads.")

    content = await file.read()
    from starlette.concurrency import run_in_threadpool
    ocr_result = await run_in_threadpool(
        DocumentProcessor.validate_and_ocr_image,
        file.filename,
        content,
    )

    # Log Audit Event
    client_ip = request.client.host if request.client else None
    user_agent = request.headers.get("user-agent")
    audit_service = AuditService(db)
    audit_service.log_event(
        user_id=current_user.uid,
        action="SCREENSHOT_OCR_PROCESSED",
        resource_type="screenshot_ocr",
        resource_id=file.filename,
        ip_address=client_ip,
        user_agent=user_agent,
        metadata={"filename": file.filename, "word_count": ocr_result["wordCount"]},
    )

    return ScreenshotOcrResponse(**ocr_result)
