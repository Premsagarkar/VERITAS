from typing import Any, Optional

from pydantic import BaseModel, Field


class ErrorDetail(BaseModel):
    code: str = Field(..., description="Machine-readable error code (e.g. UNAUTHORIZED, NOT_FOUND, VALIDATION_ERROR)")
    message: str = Field(..., description="Human-readable explanation of the error")
    details: Optional[Any] = Field(None, description="Optional granular error details or validation violations")


class ErrorResponse(BaseModel):
    error: ErrorDetail
