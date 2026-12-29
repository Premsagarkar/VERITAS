import uuid
from datetime import datetime, timezone

from backend.app.core.database import Base
from sqlalchemy import Column, DateTime, Float, Integer, String, Text


def utc_now():
    return datetime.now(timezone.utc)


class Job(Base):
    __tablename__ = "jobs"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String(128), index=True, nullable=False)
    verification_id = Column(String(36), index=True, nullable=True)
    text = Column(Text, nullable=False)
    status = Column(String(32), default="QUEUED", nullable=False)  # QUEUED, PROCESSING, RETRIEVING_EVIDENCE, ANALYZING, COMPLETED, FAILED
    stage = Column(String(64), default="PREPARING", nullable=True)
    stage_message = Column(String(255), nullable=True)
    progress = Column(Float, default=0.0, nullable=False)
    verdict = Column(String(32), nullable=True)  # SUPPORTED, CONTRADICTED, UNSUPPORTED, MIXED
    confidence_score = Column(Float, nullable=True)
    claims_count = Column(Integer, default=0, nullable=False)
    error_message = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), default=utc_now, nullable=False)
    updated_at = Column(DateTime(timezone=True), default=utc_now, onupdate=utc_now, nullable=False)
