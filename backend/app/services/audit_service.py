from typing import Any, Dict, List, Optional

from backend.app.models.audit_log import AuditLog
from backend.app.repositories.audit_repository import AuditLogRepository
from sqlalchemy.orm import Session

SENSITIVE_FIELD_NAMES = {
    "password",
    "token",
    "access_token",
    "refresh_token",
    "id_token",
    "secret",
    "apikey",
    "api_key",
    "credentials",
    "authorization",
    "current_password",
    "new_password",
}


def sanitize_metadata(data: Optional[Dict[str, Any]]) -> Optional[Dict[str, Any]]:
    if not data or not isinstance(data, dict):
        return data

    sanitized: Dict[str, Any] = {}
    for k, v in data.items():
        k_lower = str(k).lower().replace("-", "_")
        if any(secret_term in k_lower for secret_term in SENSITIVE_FIELD_NAMES):
            sanitized[k] = "[REDACTED]"
        elif isinstance(v, dict):
            sanitized[k] = sanitize_metadata(v)
        elif isinstance(v, list):
            sanitized[k] = [
                sanitize_metadata(item) if isinstance(item, dict) else item
                for item in v
            ]
        else:
            sanitized[k] = v
    return sanitized


class AuditService:
    def __init__(self, db: Session):
        self.repository = AuditLogRepository(db)

    def log_event(
        self,
        user_id: str,
        action: str,
        resource_type: Optional[str] = None,
        resource_id: Optional[str] = None,
        ip_address: Optional[str] = None,
        user_agent: Optional[str] = None,
        metadata: Optional[Dict[str, Any]] = None,
    ) -> AuditLog:
        clean_meta = sanitize_metadata(metadata)
        return self.repository.log_action(
            user_id=user_id,
            action=action.upper(),
            resource_type=resource_type,
            resource_id=resource_id,
            ip_address=ip_address,
            user_agent=user_agent,
            metadata_json=clean_meta,
        )

    def get_user_logs(
        self,
        user_id: str,
        limit: int = 50,
        offset: int = 0,
        action: Optional[str] = None,
    ) -> List[AuditLog]:
        return self.repository.list_by_user(
            user_id=user_id,
            limit=limit,
            offset=offset,
            action=action.upper() if action else None,
        )
