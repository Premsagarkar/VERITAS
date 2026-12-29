import uuid
from datetime import datetime, timezone

from backend.app.core.database import Base
from sqlalchemy import JSON, Column, DateTime, String


def utc_now():
    return datetime.now(timezone.utc)


class AuditLog(Base):
    __tablename__ = "audit_logs"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String(128), index=True, nullable=False)
    action = Column(String(64), nullable=False)  # e.g., AUTH_LOGIN, VERIFICATION_CREATED, REPORT_EXPORTED
    resource_type = Column(String(64), nullable=True)
    resource_id = Column(String(128), nullable=True)
    ip_address = Column(String(45), nullable=True)
    user_agent = Column(String(256), nullable=True)
    metadata_json = Column(JSON, nullable=True)  # sanitized JSON metadata
    created_at = Column(DateTime(timezone=True), default=utc_now, nullable=False)
