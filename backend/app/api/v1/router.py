from backend.app.api.v1.endpoints import (
    admin,
    analytics,
    assistant,
    audit,
    citations,
    documents,
    health,
    jobs,
    notifications,
    profile,
    reports,
    users,
    verifications,
)
from fastapi import APIRouter

api_router = APIRouter()

api_router.include_router(health.router, tags=["Health"])
api_router.include_router(profile.router, tags=["Profile"])
api_router.include_router(admin.router, tags=["Admin"])
api_router.include_router(audit.router, tags=["Audit"])
api_router.include_router(verifications.router, tags=["Verifications"])
api_router.include_router(citations.router, tags=["Citations"])
api_router.include_router(jobs.router, tags=["Jobs"])
api_router.include_router(analytics.router, tags=["Analytics"])
api_router.include_router(reports.router, tags=["Reports"])
api_router.include_router(documents.router, tags=["Documents & OCR"])
api_router.include_router(notifications.router, tags=["Notifications"])
api_router.include_router(users.router, tags=["Users & Privacy"])
api_router.include_router(assistant.router, tags=["Universal Assistant"])

