import uuid
from datetime import datetime, timezone

from backend.app.core.database import Base
from sqlalchemy import Column, DateTime, Float, Integer, String


def utc_now():
    return datetime.now(timezone.utc)


class UsageEvent(Base):
    __tablename__ = "usage_events"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String(128), index=True, nullable=False)
    event_type = Column(String(64), nullable=False)  # e.g., LLM_CLAIM_EXTRACTION, LLM_STANCE_CLASSIFICATION
    tokens_used = Column(Integer, default=0, nullable=False)
    cost_usd = Column(Float, default=0.0, nullable=False)
    latency_ms = Column(Integer, default=0, nullable=False)
    model_name = Column(String(64), nullable=True)
    created_at = Column(DateTime(timezone=True), default=utc_now, nullable=False)
