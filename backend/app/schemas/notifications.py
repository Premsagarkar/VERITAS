from typing import Optional
from pydantic import BaseModel, Field


class NotificationTokenRequest(BaseModel):
    token: str = Field(..., min_length=10, max_length=1000, description="FCM device registration token")
    deviceType: Optional[str] = Field("android", max_length=50)
    appVersion: Optional[str] = Field("1.0.0", max_length=50)


class NotificationTokenResponse(BaseModel):
    success: bool = True
    message: str = "Notification token registered successfully."


class UserDataExportResponse(BaseModel):
    userId: str
    email: str
    exportedAt: str
    profile: dict
    verifications: list
    stats: dict
    auditLogs: list
