from typing import Dict, Optional

from backend.app.core.database import get_db
from backend.app.core.rate_limit import limiter
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.models.job import Job
from backend.app.models.user import User, utc_now
from backend.app.schemas.profile import (
    UserProfileResponse,
    UserProfileUpdate,
    VerificationStatsSchema,
)
from backend.app.services.audit_service import AuditService
from fastapi import APIRouter, Depends, Request, status
from sqlalchemy import case, func, select
from sqlalchemy.orm import Session

router = APIRouter()

# In-memory preference cache for local profile state simulation
_USER_PREFERENCES: Dict[str, Dict] = {}


def _get_or_create_user(
    db: Session, current_user: AuthenticatedUser, display_name: Optional[str] = None
) -> User:
    stmt = select(User).where(User.firebase_uid == current_user.uid)
    user = db.execute(stmt).scalar_one_or_none()
    if not user:
        user = User(
            firebase_uid=current_user.uid,
            email=current_user.email or f"{current_user.uid}@veritas.ai",
            name=display_name or current_user.claims.get("name"),
        )
        db.add(user)
        db.commit()
        db.refresh(user)
    else:
        if display_name and not user.name:
            user.name = display_name
        user.updated_at = utc_now()
        db.commit()
        db.refresh(user)
    return user


def _get_user_stats(db: Session, user_id: str) -> VerificationStatsSchema:
    """
    Counts real saved verification reports for the user.
    Counting rule: each saved verification report increments total_verifications by 1,
    and increments supported/contradicted/unsupported by its final document/response verdict.
    Reads Firestore saved verifications first, falling back to SQL jobs table.
    """
    try:
        from backend.app.services.firestore_service import FirestoreService
        fs = FirestoreService.get_instance()
        items, _, _, total_count = fs.list_verifications(owner_id=user_id, limit=500)
        if items:
            supp = sum(1 for v in items if str(v.get("verdict", "")).upper() == "SUPPORTED")
            contra = sum(1 for v in items if str(v.get("verdict", "")).upper() == "CONTRADICTED")
            unsupp = sum(1 for v in items if str(v.get("verdict", "")).upper() == "UNSUPPORTED")
            return VerificationStatsSchema(
                total_verifications=max(total_count, len(items)),
                supported_count=supp,
                contradicted_count=contra,
                unsupported_count=unsupp,
            )
    except Exception:
        pass

    # Fallback: Query real statistics from SQL jobs table
    stmt = (
        select(
            func.count(Job.id).label("total"),
            func.sum(case((Job.verdict == "SUPPORTED", 1), else_=0)).label("supported"),
            func.sum(case((Job.verdict == "CONTRADICTED", 1), else_=0)).label("contradicted"),
            func.sum(case((Job.verdict == "UNSUPPORTED", 1), else_=0)).label("unsupported"),
        )
        .where(Job.user_id == user_id)
    )
    row = db.execute(stmt).one_or_none()
    if row and row.total is not None and row.total > 0:
        return VerificationStatsSchema(
            total_verifications=row.total or 0,
            supported_count=row.supported or 0,
            contradicted_count=row.contradicted or 0,
            unsupported_count=row.unsupported or 0,
        )
    return VerificationStatsSchema(
        total_verifications=0,
        supported_count=0,
        contradicted_count=0,
        unsupported_count=0,
    )


@router.post(
    "/profile/register",
    response_model=UserProfileResponse,
    status_code=status.HTTP_200_OK,
    summary="Register / Sync User Record (Idempotent)",
)
@limiter.limit("10/minute")
async def register_profile(
    request: Request,
    payload: Optional[UserProfileUpdate] = None,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> UserProfileResponse:
    """Creates or ensures user record exists in backend DB, writing account_created audit log."""
    stmt = select(User).where(User.firebase_uid == current_user.uid)
    existing_user = db.execute(stmt).scalar_one_or_none()

    display_name = payload.display_name if payload else current_user.claims.get("name")
    user = _get_or_create_user(db, current_user, display_name)

    if not existing_user:
        client_ip = request.client.host if request.client else None
        user_agent = request.headers.get("user-agent")
        AuditService(db).log_event(
            user_id=current_user.uid,
            action="account_created",
            resource_type="user",
            resource_id=current_user.uid,
            ip_address=client_ip,
            user_agent=user_agent,
            metadata={"email": user.email, "name": user.name},
        )

    return await get_profile(current_user=current_user, db=db)


@router.get("/profile", response_model=UserProfileResponse, summary="Get Current User Profile")
async def get_profile(
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> UserProfileResponse:
    """Returns the authenticated user's profile and verification statistics, ensuring DB sync."""
    user = _get_or_create_user(db, current_user)
    user_prefs = _USER_PREFERENCES.get(current_user.uid, {})
    stats = _get_user_stats(db, current_user.uid)

    return UserProfileResponse(
        uid=current_user.uid,
        email=current_user.email,
        email_verified=current_user.email_verified,
        display_name=user_prefs.get("display_name", current_user.claims.get("name")),
        photo_url=user_prefs.get("photo_url", current_user.claims.get("picture")),
        is_admin=current_user.is_admin,
        theme=user_prefs.get("theme", "system"),
        notification_settings=user_prefs.get(
            "notification_settings",
            {"email": True, "push": True, "job_completed": True},
        ),
        stats=stats,
    )


@router.patch("/profile", response_model=UserProfileResponse, summary="Update User Profile Preferences")
async def update_profile(
    payload: UserProfileUpdate,
    request: Request,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> UserProfileResponse:
    """Updates display name, theme, or notification preferences for the authenticated user."""
    user_prefs = _USER_PREFERENCES.setdefault(current_user.uid, {})

    updated_fields = {}
    if payload.display_name is not None:
        user_prefs["display_name"] = payload.display_name
        updated_fields["display_name"] = payload.display_name
    if payload.photo_url is not None:
        user_prefs["photo_url"] = payload.photo_url
        updated_fields["photo_url"] = payload.photo_url
    if payload.theme is not None:
        user_prefs["theme"] = payload.theme
        updated_fields["theme"] = payload.theme
    if payload.notification_settings is not None:
        current_settings = user_prefs.get("notification_settings", {"email": True, "push": True, "job_completed": True})
        current_settings.update(payload.notification_settings)
        user_prefs["notification_settings"] = current_settings
        updated_fields["notification_settings"] = payload.notification_settings

    # Log audit event
    audit_service = AuditService(db)
    client_ip = request.client.host if request.client else None
    user_agent = request.headers.get("user-agent")

    audit_service.log_event(
        user_id=current_user.uid,
        action="ACCOUNT_UPDATED",
        resource_type="profile",
        resource_id=current_user.uid,
        ip_address=client_ip,
        user_agent=user_agent,
        metadata={"updated_fields": list(updated_fields.keys())},
    )

    stats = _get_user_stats(db, current_user.uid)

    return UserProfileResponse(
        uid=current_user.uid,
        email=current_user.email,
        email_verified=current_user.email_verified,
        display_name=user_prefs.get("display_name", current_user.claims.get("name")),
        photo_url=user_prefs.get("photo_url", current_user.claims.get("picture")),
        is_admin=current_user.is_admin,
        theme=user_prefs.get("theme", "system"),
        notification_settings=user_prefs.get(
            "notification_settings",
            {"email": True, "push": True, "job_completed": True},
        ),
        stats=stats,
    )
