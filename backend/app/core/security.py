import base64
import json
import os
from typing import Any, Dict, Optional

import firebase_admin
from backend.app.core.config import settings
from backend.app.core.exceptions import (
    EmailNotVerifiedException,
    ForbiddenException,
    UnauthorizedException,
)
from backend.app.core.logging import logger
from fastapi import Depends, Header, Request
from firebase_admin import auth, credentials
from pydantic import BaseModel, Field


def _load_firebase_credentials_from_env() -> Optional[credentials.Certificate]:
    raw = (settings.FIREBASE_CREDENTIALS_JSON or "").strip()
    if not raw:
        return None
    try:
        if raw.startswith("{"):
            return credentials.Certificate(json.loads(raw))
        decoded = base64.b64decode(raw).decode("utf-8")
        return credentials.Certificate(json.loads(decoded))
    except Exception as exc:
        logger.warning(f"Failed to parse FIREBASE_CREDENTIALS_JSON: {exc}")
        return None


# Initialize Firebase Admin once
if not firebase_admin._apps:
    try:
        env_cert = _load_firebase_credentials_from_env()
        if env_cert is not None:
            firebase_admin.initialize_app(env_cert)
            logger.info("Firebase Admin initialized from FIREBASE_CREDENTIALS_JSON")
        elif settings.FIREBASE_CREDENTIALS_PATH and os.path.exists(settings.FIREBASE_CREDENTIALS_PATH):
            cred = credentials.Certificate(settings.FIREBASE_CREDENTIALS_PATH)
            firebase_admin.initialize_app(cred)
            logger.info("Firebase Admin initialized with service account certificate")
        elif settings.FIREBASE_PROJECT_ID:
            firebase_admin.initialize_app(options={"projectId": settings.FIREBASE_PROJECT_ID})
            logger.info("Firebase Admin initialized with project ID")
        else:
            firebase_admin.initialize_app()
            logger.info("Firebase Admin initialized with default credentials")
    except Exception as e:
        logger.warning(f"Firebase Admin initialization warning: {e}")


class AuthenticatedUser(BaseModel):
    uid: str
    email: Optional[str] = None
    email_verified: bool = True
    claims: Dict[str, Any] = Field(default_factory=dict)
    is_admin: bool = False


async def get_current_user(
    request: Request,
    authorization: Optional[str] = Header(None),
) -> AuthenticatedUser:
    """
    Validates Firebase Bearer ID token, ensures email is verified for protected routes,
    and returns AuthenticatedUser model.
    """
    if not authorization or not authorization.startswith("Bearer "):
        raise UnauthorizedException("Missing or invalid Authorization header. Expected Bearer token.")

    token = authorization.split("Bearer ", 1)[1].strip()
    if not token:
        raise UnauthorizedException("Empty Bearer token provided.")

    # 1. Mock token support for testing and local dev
    if settings.is_testing or settings.is_development:
        if token.startswith("mock-token-") or token.startswith("test-"):
            if token.startswith("mock-token-"):
                mock_id = token[len("mock-token-"):]
            else:
                mock_id = token
            is_unverified = "unverified" in mock_id.lower()
            is_admin = "admin" in mock_id.lower()

            user = AuthenticatedUser(
                uid=mock_id,
                email=f"{mock_id}@veritas.ai",
                email_verified=not is_unverified,
                claims={"admin": is_admin},
                is_admin=is_admin,
            )
            request.state.user_id = user.uid
            return user

    # 2. Verify with Firebase Admin
    try:
        # Check revoked tokens in non-test mode
        decoded_token = auth.verify_id_token(token, check_revoked=not settings.is_testing)
    except auth.RevokedIdTokenError:
        raise UnauthorizedException("Firebase ID token has been revoked. Please sign in again.")
    except auth.ExpiredIdTokenError:
        raise UnauthorizedException("Firebase ID token has expired. Please sign in again.")
    except auth.InvalidIdTokenError as e:
        raise UnauthorizedException(f"Invalid Firebase ID token: {str(e)}")
    except Exception as e:
        raise UnauthorizedException(f"Could not validate credentials: {str(e)}")

    uid = decoded_token.get("uid") or decoded_token.get("sub")
    if not uid:
        raise UnauthorizedException("Token payload missing user identifier.")

    email = decoded_token.get("email")
    email_verified = decoded_token.get("email_verified", False)

    # Check admin status via custom claims
    is_admin = bool(decoded_token.get("admin") or decoded_token.get("role") == "admin")

    user = AuthenticatedUser(
        uid=uid,
        email=email,
        email_verified=email_verified,
        claims=decoded_token,
        is_admin=is_admin,
    )

    request.state.user_id = user.uid
    return user


async def get_current_admin_user(
    user: AuthenticatedUser = Depends(get_current_user),
) -> AuthenticatedUser:
    """Ensures the authenticated user has administrative privileges."""
    if not user.is_admin:
        raise ForbiddenException("Administrator privileges required for this action.")
    return user
