from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.schemas.analytics import UserAnalyticsResponse
from backend.app.services.firestore_service import FirestoreService
from fastapi import APIRouter, Depends

router = APIRouter()


@router.get(
    "/analytics/me",
    response_model=UserAnalyticsResponse,
    summary="Get User Verification Analytics",
)
async def get_my_analytics(
    current_user: AuthenticatedUser = Depends(get_current_user),
) -> UserAnalyticsResponse:
    """Computes and returns verification statistics and verdict percentages for current user."""
    firestore_service = FirestoreService.get_instance()
    analytics_data = firestore_service.get_user_analytics(current_user.uid)
    return UserAnalyticsResponse(**analytics_data)
