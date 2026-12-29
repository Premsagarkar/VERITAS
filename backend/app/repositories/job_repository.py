from typing import List, Optional

from backend.app.models.job import Job
from backend.app.repositories.base import BaseRepository
from sqlalchemy import select
from sqlalchemy.orm import Session


class JobRepository(BaseRepository[Job]):
    def __init__(self, db: Session):
        super().__init__(Job, db)

    def create_job(
        self,
        user_id: str,
        text: str,
        status: str = "QUEUED",
        verification_id: Optional[str] = None,
        stage: str = "PREPARING",
        stage_message: Optional[str] = "Verification queued",
        progress: float = 0.0,
    ) -> Job:
        job = Job(
            user_id=user_id,
            text=text,
            status=status,
            verification_id=verification_id,
            stage=stage,
            stage_message=stage_message,
            progress=progress,
        )
        return self.create(job)

    def get_by_user_and_id(self, user_id: str, job_id: str) -> Optional[Job]:
        stmt = select(Job).where(Job.user_id == user_id, Job.id == job_id)
        return self.db.scalars(stmt).first()

    def get_by_verification_id(self, user_id: str, verification_id: str) -> Optional[Job]:
        stmt = select(Job).where(Job.user_id == user_id, Job.verification_id == verification_id)
        return self.db.scalars(stmt).first()

    def list_by_user(self, user_id: str, limit: int = 50, offset: int = 0) -> List[Job]:
        stmt = (
            select(Job)
            .where(Job.user_id == user_id)
            .order_by(Job.created_at.desc())
            .limit(limit)
            .offset(offset)
        )
        return list(self.db.scalars(stmt).all())

    def update_job_status(
        self,
        job: Job,
        status: str,
        stage: Optional[str] = None,
        stage_message: Optional[str] = None,
        progress: Optional[float] = None,
        verdict: Optional[str] = None,
        confidence_score: Optional[float] = None,
        claims_count: Optional[int] = None,
        error_message: Optional[str] = None,
    ) -> Job:
        job.status = status
        if stage is not None:
            job.stage = stage
        if stage_message is not None:
            job.stage_message = stage_message
        if progress is not None:
            job.progress = progress
        if verdict is not None:
            job.verdict = verdict
        if confidence_score is not None:
            job.confidence_score = confidence_score
        if claims_count is not None:
            job.claims_count = claims_count
        if error_message is not None:
            job.error_message = error_message
        self.db.commit()
        self.db.refresh(job)
        return job
