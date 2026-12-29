from typing import Dict, Optional

from pydantic import BaseModel, Field


class VerificationStatsSchema(BaseModel):
    total_verifications: int = Field(default=0)
    supported_count: int = Field(default=0)
    contradicted_count: int = Field(default=0)
    unsupported_count: int = Field(default=0)


class UserProfileResponse(BaseModel):
    uid: str
    email: Optional[str] = None
    email_verified: bool = True
    display_name: Optional[str] = None
    photo_url: Optional[str] = None
    is_admin: bool = False
    theme: str = "system"
    notification_settings: Dict[str, bool] = Field(
        default_factory=lambda: {"email": True, "push": True, "job_completed": True}
    )
    stats: VerificationStatsSchema = Field(default_factory=VerificationStatsSchema)


class UserProfileUpdate(BaseModel):
    display_name: Optional[str] = Field(None, min_length=2, max_length=100)
    photo_url: Optional[str] = None
    theme: Optional[str] = Field(None, pattern="^(system|light|dark)$")
    notification_settings: Optional[Dict[str, bool]] = None
