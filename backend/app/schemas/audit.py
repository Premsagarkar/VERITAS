from datetime import datetime
from typing import Any, Dict, Optional

from pydantic import BaseModel, Field


class AuditLogCreate(BaseModel):
    action: str = Field(..., description="Action performed, e.g. AUTH_LOGIN, VERIFICATION_CREATED, REPORT_EXPORTED")
    resource_type: Optional[str] = Field(None, description="Target resource type, e.g. verification, profile, report")
    resource_id: Optional[str] = Field(None, description="Optional ID of affected resource")
    metadata: Optional[Dict[str, Any]] = Field(None, description="Arbitrary sanitized event metadata")


class AuditLogResponse(BaseModel):
    id: str
    user_id: str
    action: str
    resource_type: Optional[str] = None
    resource_id: Optional[str] = None
    ip_address: Optional[str] = None
    user_agent: Optional[str] = None
    metadata_json: Optional[Dict[str, Any]] = None
    created_at: datetime

    class Config:
        from_attributes = True
