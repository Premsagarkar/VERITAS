from backend.app.core.config import settings
from fastapi import Request
from slowapi import Limiter
from slowapi.util import get_remote_address


def get_user_or_ip_identifier(request: Request) -> str:
    """Extracts authenticated user ID if present on request.state, otherwise falls back to client IP."""
    if hasattr(request.state, "user_id") and request.state.user_id:
        return f"user:{request.state.user_id}"

    # Check authorization header if user_id not yet populated in state
    auth_header = request.headers.get("Authorization")
    if auth_header and auth_header.startswith("Bearer "):
        token = auth_header.split(" ")[1]
        # In dev/testing mock tokens
        if token.startswith("mock-"):
            return f"user:{token}"

    return f"ip:{get_remote_address(request)}"


limiter = Limiter(
    key_func=get_user_or_ip_identifier,
    default_limits=[settings.RATE_LIMIT_DEFAULT],
    enabled=True,
)
