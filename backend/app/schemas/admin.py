from typing import Any, Dict, List, Optional
from pydantic import BaseModel, Field


class FailedJobSummary(BaseModel):
    jobId: str
    verificationId: Optional[str] = None
    errorCategory: str
    errorMessage: Optional[str] = None
    createdAt: str
    durationMs: Optional[int] = None


class AdminMetricsResponse(BaseModel):
    usersCount: int
    totalJobs: int
    jobsByStatus: Dict[str, int]
    claimsProcessed: int
    systemErrors: int
    averageProcessingTimeMs: float
    stageDurationsMs: Dict[str, float]
    apiUsagePerProvider: Dict[str, Dict[str, Any]]
    storageUsage: Dict[str, int]
    failedJobs: List[FailedJobSummary]
