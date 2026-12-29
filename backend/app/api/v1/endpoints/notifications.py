from backend.app.core.rate_limit import limiter
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.schemas.notifications import NotificationTokenRequest, NotificationTokenResponse
from backend.app.services.firestore_service import FirestoreService
from backend.app.services.notification_service import NotificationService
from fastapi import APIRouter, Depends, Request, status

router = APIRouter()


@router.post(
    "/notifications/token",
    response_model=NotificationTokenResponse,
    status_code=status.HTTP_200_OK,
    summary="Register FCM Device Token",
)
@limiter.limit("20/minute")
async def register_device_token(
    payload: NotificationTokenRequest,
    request: Request,
    current_user: AuthenticatedUser = Depends(get_current_user),
) -> NotificationTokenResponse:
    """Registers or updates the user's Firebase Cloud Messaging token for push notifications."""
    firestore = FirestoreService.get_instance()
    user_doc = firestore.get_user(current_user.uid) or {}
    user_doc.update({
        "fcmToken": payload.token,
        "deviceType": payload.deviceType,
        "appVersion": payload.appVersion,
    })
    firestore.create_user(current_user.uid, user_doc)
    return NotificationTokenResponse(success=True, message="FCM device token registered.")


@router.post(
    "/notifications/test",
    response_model=NotificationTokenResponse,
    status_code=status.HTTP_200_OK,
    summary="Send Test Push Notification",
)
@limiter.limit("5/minute")
async def send_test_notification(
    request: Request,
    current_user: AuthenticatedUser = Depends(get_current_user),
) -> NotificationTokenResponse:
    """Dispatches a test push notification to verify device token reception."""
    firestore = FirestoreService.get_instance()
    user_doc = firestore.get_user(current_user.uid) or {}
    token = user_doc.get("fcmToken")
    if not token:
        return NotificationTokenResponse(
            success=False,
            message="No FCM token found for user. Please grant notification permission in app.",
        )

    NotificationService.send_push_notification(
        fcm_token=token,
        title="VERITAS Notification Test",
        body="Push notification delivery is functioning properly!",
        data={"type": "test_notification"},
    )
    return NotificationTokenResponse(success=True, message="Test push notification dispatched.")
