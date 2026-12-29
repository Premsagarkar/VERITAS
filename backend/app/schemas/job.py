from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class JobCreate(BaseModel):
    text: str = Field(..., min_length=5, description="Text/claims/response to be verified")


class JobResponse(BaseModel):
    id: str
    user_id: str
    text: str
    status: str
    verdict: Optional[str] = None
    confidence_score: Optional[float] = None
    claims_count: int = 0
    error_message: Optional[str] = None
    created_at: datetime
    updated_at: datetime

    class Config:
        from_attributes = True
