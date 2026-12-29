from backend.app.core.database import get_db
from backend.app.core.exceptions import NotFoundException
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.repositories.job_repository import JobRepository
from backend.app.schemas.verification import JobStatusResponse
from backend.app.services.firestore_service import FirestoreService
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

router = APIRouter()


@router.get(
    "/jobs/{job_id}",
    response_model=JobStatusResponse,
    summary="Get Job Status and Progress",
)
async def get_job_status(
    job_id: str,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> JobStatusResponse:
    """
    Returns job status, stage progress, and verdict (if completed).
    Checks ownership; foreign IDs return 404.
    """
    firestore_service = FirestoreService.get_instance()
    f_job = firestore_service.get_job(job_id, owner_id=current_user.uid)

    if f_job:
        return JobStatusResponse(
            jobId=f_job.get("jobId", job_id),
            verificationId=f_job.get("verificationId"),
            status=f_job.get("status", "QUEUED"),
            stage=f_job.get("stage"),
            stageMessage=f_job.get("stageMessage"),
            progress=f_job.get("progress", 0.0),
            verdict=f_job.get("verdict"),
            confidenceScore=f_job.get("confidenceScore"),
            claimsCount=f_job.get("claimsCount", 0),
            errorMessage=f_job.get("errorMessage"),
            createdAt=f_job.get("createdAt", ""),
            updatedAt=f_job.get("updatedAt", ""),
        )

    # Fallback to PostgreSQL
    job_repo = JobRepository(db)
    db_job = job_repo.get_by_user_and_id(current_user.uid, job_id)
    if not db_job:
        raise NotFoundException("Job not found.")

    return JobStatusResponse(
        jobId=db_job.id,
        verificationId=db_job.verification_id,
        status=db_job.status,
        stage=db_job.stage,
        stageMessage=db_job.stage_message,
        progress=db_job.progress,
        verdict=db_job.verdict,
        confidenceScore=db_job.confidence_score,
        claimsCount=db_job.claims_count,
        errorMessage=db_job.error_message,
        createdAt=db_job.created_at.isoformat() if db_job.created_at else "",
        updatedAt=db_job.updated_at.isoformat() if db_job.updated_at else "",
    )
