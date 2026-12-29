from typing import Any, Dict, Optional
from backend.app.core.logging import logger
from backend.app.services.firestore_service import FirestoreService

try:
    from firebase_admin import messaging
except ImportError:
    messaging = None


class NotificationService:
    @staticmethod
    def send_push_notification(
        fcm_token: str,
        title: str,
        body: str,
        data: Optional[Dict[str, str]] = None,
    ) -> bool:
        """Sends a Firebase Cloud Messaging push notification to a device token."""
        if not fcm_token or not messaging:
            logger.info(f"[PushNotification Simulated] To: {fcm_token[:10]}... | {title}: {body}")
            return True

        try:
            message = messaging.Message(
                notification=messaging.Notification(title=title, body=body),
                data=data or {},
                token=fcm_token,
            )
            response = messaging.send(message)
            logger.info(f"Successfully sent FCM push notification: {response}")
            return True
        except Exception as e:
            logger.warning(f"Failed to send FCM push notification: {e}")
            return False

    @staticmethod
    def notify_job_completion(
        user_id: str,
        job_id: str,
        verification_id: str,
        status: str,
        title: Optional[str] = None,
    ) -> bool:
        """Looks up user's FCM token from Firestore and dispatches a completion notification."""
        try:
            firestore = FirestoreService.get_instance()
            user_doc = firestore.get_user(user_id)
            if not user_doc:
                return False

            # Check notification settings
            settings = user_doc.get("notificationSettings", {})
            if settings.get("pushNotificationsEnabled", True) is False:
                return False

            fcm_token = user_doc.get("fcmToken")
            if not fcm_token:
                return False

            if status == "COMPLETED":
                notif_title = "Verification Complete"
                notif_body = f"Your fact-check for '{title or 'claims'}' has finished."
            else:
                notif_title = "Verification Failed"
                notif_body = f"Your verification job encountered an issue: {title or 'Verification'}"

            return NotificationService.send_push_notification(
                fcm_token=fcm_token,
                title=notif_title,
                body=notif_body,
                data={
                    "jobId": job_id,
                    "verificationId": verification_id,
                    "status": status,
                    "click_action": "FLUTTER_NOTIFICATION_CLICK",
                },
            )
        except Exception as e:
            logger.warning(f"Error notifying job completion for user {user_id}: {e}")
            return False
