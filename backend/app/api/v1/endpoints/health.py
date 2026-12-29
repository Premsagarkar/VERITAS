from backend.app.core.config import settings
from backend.app.core.database import check_database_health
from backend.app.schemas.health import HealthResponse
from fastapi import APIRouter, status
from fastapi.responses import JSONResponse

router = APIRouter()


@router.get("/health", response_model=HealthResponse, summary="Service Health Check")
async def health_check() -> HealthResponse:
    """Public health check endpoint returning system status and current environment."""
    return HealthResponse(
        status="healthy",
        environment=settings.ENV,
    )


@router.get("/ready", summary="Service Readiness Check")
async def readiness_check():
    """Readiness probe verifying database connectivity for production orchestrators."""
    db_ok, db_err = check_database_health()
    if not db_ok:
        return JSONResponse(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            content={
                "status": "not_ready",
                "environment": settings.ENV,
                "database": "unavailable",
                "detail": db_err or "Database check failed",
            },
        )
    return {
        "status": "ready",
        "environment": settings.ENV,
        "database": "connected",
    }
