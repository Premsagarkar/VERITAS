#!/usr/bin/env python3
"""
VERITAS Admin Claim Provisioning Script
Grants or revokes the Firebase custom claim `admin=true` for a specified user email.

Usage:
    python backend/scripts/set_admin.py user@example.com
    python backend/scripts/set_admin.py --email user@example.com
    python backend/scripts/set_admin.py --email user@example.com --revoke
"""

import argparse
import os
import sys

# Ensure backend package can be imported
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "../..")))

import firebase_admin
from firebase_admin import auth, credentials
from backend.app.core.config import settings


def init_firebase():
    """Initializes Firebase Admin SDK if not already initialized."""
    if not firebase_admin._apps:
        if settings.FIREBASE_CREDENTIALS_PATH and os.path.exists(settings.FIREBASE_CREDENTIALS_PATH):
            cred = credentials.Certificate(settings.FIREBASE_CREDENTIALS_PATH)
            firebase_admin.initialize_app(cred)
        elif settings.FIREBASE_PROJECT_ID:
            firebase_admin.initialize_app(options={"projectId": settings.FIREBASE_PROJECT_ID})
        else:
            try:
                firebase_admin.initialize_app()
            except Exception as e:
                print(f"[WARN] Firebase Admin initialized with default/mock credentials: {e}")


def set_admin_claim(email: str, is_admin: bool = True) -> bool:
    """Sets or revokes admin=true custom claim for the specified email."""
    init_firebase()
    email_clean = email.strip().lower()

    try:
        user = auth.get_user_by_email(email_clean)
    except auth.UserNotFoundError:
        print(f"[ERROR] User with email '{email_clean}' not found in Firebase.")
        return False
    except Exception as e:
        print(f"[ERROR] Failed to lookup user '{email_clean}': {e}")
        return False

    current_claims = user.custom_claims or {}
    updated_claims = {**current_claims, "admin": is_admin}
    if not is_admin:
        updated_claims.pop("admin", None)

    try:
        auth.set_custom_user_claims(user.uid, updated_claims)
        action_str = "granted to" if is_admin else "revoked from"
        print(f"[SUCCESS] Admin claim successfully {action_str} {email_clean} (UID: {user.uid}).")
        print(f"[INFO] New custom claims: {updated_claims}")
        print("[NOTE] User must refresh their ID token or re-login for new claims to take effect.")
        return True
    except Exception as e:
        print(f"[ERROR] Failed to update custom claims for user '{user.uid}': {e}")
        return False


def main():
    parser = argparse.ArgumentParser(description="Grant or revoke admin custom claims for VERITAS users.")
    parser.add_argument("pos_email", nargs="?", help="Email address of the user")
    parser.add_argument("--email", "-e", dest="flag_email", help="Email address of the user")
    parser.add_argument("--revoke", action="store_true", help="Revoke admin claim instead of granting")

    args = parser.parse_args()
    target_email = args.flag_email or args.pos_email

    if not target_email:
        parser.print_help()
        sys.exit(1)

    success = set_admin_claim(target_email, is_admin=not args.revoke)
    sys.exit(0 if success else 1)


if __name__ == "__main__":
    main()
