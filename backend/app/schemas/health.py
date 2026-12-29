from datetime import datetime, timezone

from pydantic import BaseModel, Field


class HealthResponse(BaseModel):
    status: str = Field(default="healthy", description="System health status")
    environment: str = Field(..., description="Current running environment (dev, test, prod)")
    timestamp: str = Field(
        default_factory=lambda: datetime.now(timezone.utc).isoformat(),
        description="Current UTC timestamp",
    )
    version: str = Field(default="1.0.0", description="API version")
