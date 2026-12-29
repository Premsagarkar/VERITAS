import json
import os
import re
import secrets
import string
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

# Add project root to sys.path
PROJECT_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(PROJECT_ROOT))

# Initialize backend and Firebase Admin
import backend.app.core.security  # noqa: F401
from backend.app.core.database import SessionLocal
from backend.app.models.user import User
from firebase_admin import auth, firestore


def get_public_api_key() -> str:
    """Extract public API key from lib/firebase_options.dart."""
    options_file = PROJECT_ROOT / "lib" / "firebase_options.dart"
    content = options_file.read_text(encoding="utf-8")
    match = re.search(r"apiKey:\s*['\"]([^'\"]+)['\"]", content)
    if not match:
        raise ValueError("Could not extract public apiKey from lib/firebase_options.dart")
    return match.group(1)


def generate_random_password(length: int = 16) -> str:
    alphabet = string.ascii_letters + string.digits + "!@#$%^&*"
    return "".join(secrets.choice(alphabet) for _ in range(length))


def make_http_request(url: str, method: str = "GET", headers: dict = None, data: dict = None):
    req_headers = {"Content-Type": "application/json"}
    if headers:
        req_headers.update(headers)

    body = json.dumps(data).encode("utf-8") if data is not None else None
    req = urllib.request.Request(url, data=body, headers=req_headers, method=method)

    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            resp_body = resp.read().decode("utf-8")
            return resp.status, json.loads(resp_body) if resp_body else {}
    except urllib.error.HTTPError as e:
        err_body = e.read().decode("utf-8")
        parsed = {}
        try:
            parsed = json.loads(err_body)
        except Exception:
            parsed = {"raw": err_body}
        return e.code, parsed


def get_backend_url() -> str:
    """Determine backend URL: test 8010 first, fallback to 8000 if not listening."""
    for port in (8010, 8000):
        url = f"http://127.0.0.1:{port}"
        try:
            req = urllib.request.Request(f"{url}/api/v1/health")
            with urllib.request.urlopen(req, timeout=3) as resp:
                if resp.status == 200:
                    return url
        except Exception:
            continue
    return "http://127.0.0.1:8010"


def main():
    results = []
    temp_uid = None
    temp_email = None

    backend_url = get_backend_url()
    api_key = get_public_api_key()
    fs_db = firestore.client()

    print("\n" + "=" * 65)
    print("VERITAS REGISTRATION & AUTH LOGIC VERIFICATION SUITE")
    print("=" * 65)
    print(f"[*] Target Backend URL: {backend_url}")
    print("[*] Privacy Notice: No passwords, tokens, or credentials will be logged.\n")

    try:
        # -------------------------------------------------------------
        # STEP 1: Create Temporary User via Firebase Auth REST API (signUp)
        # -------------------------------------------------------------
        rand_suffix = secrets.token_hex(4)
        temp_email = f"temp_verify_{rand_suffix}@veritas.ai"
        temp_password = generate_random_password()

        signup_url = f"https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={api_key}"
        status_code, signup_resp = make_http_request(
            signup_url,
            method="POST",
            data={
                "email": temp_email,
                "password": temp_password,
                "returnSecureToken": True,
            },
        )

        step1_ok = status_code == 200 and "idToken" in signup_resp and "localId" in signup_resp
        temp_uid = signup_resp.get("localId")
        initial_id_token = signup_resp.get("idToken")

        # Simulate client Step c: write Firestore users/{uid}
        if step1_ok and temp_uid:
            fs_db.collection("users").document(temp_uid).set({
                "userId": temp_uid,
                "name": "Integration Test User",
                "email": temp_email,
                "photo": None,
                "createdAt": firestore.SERVER_TIMESTAMP,
                "lastLogin": firestore.SERVER_TIMESTAMP,
                "preferences": {},
                "theme": "system",
                "notificationSettings": {
                    "email": True,
                    "push": True,
                    "jobCompleted": True,
                },
            })

        results.append((
            "1. REST API User SignUp (Firebase Auth)",
            "PASS" if step1_ok else "FAIL",
            f"HTTP {status_code} - UID generated: {'yes' if temp_uid else 'no'}",
        ))

        # -------------------------------------------------------------
        # STEP 2: Call POST /api/v1/profile/register (First & Idempotent Second Call)
        # -------------------------------------------------------------
        register_url = f"{backend_url}/api/v1/profile/register"
        headers = {"Authorization": f"Bearer {initial_id_token}"}

        # First call
        code1, resp1 = make_http_request(
            register_url,
            method="POST",
            headers=headers,
            data={"display_name": "Integration Test User"},
        )

        # Second call (must be idempotent)
        time.sleep(0.5)
        code2, resp2 = make_http_request(
            register_url,
            method="POST",
            headers=headers,
            data={"display_name": "Integration Test User"},
        )

        step2_ok = (
            code1 == 200
            and code2 == 200
            and resp1.get("uid") == temp_uid
            and resp2.get("uid") == temp_uid
        )
        results.append((
            "2. POST /api/v1/profile/register (Idempotency)",
            "PASS" if step2_ok else "FAIL",
            f"Call 1: {code1}, Call 2: {code2} (idempotent 200 OK)",
        ))

        # -------------------------------------------------------------
        # STEP 3: Check Firestore users/{uid} & Backend Database Row Count
        # -------------------------------------------------------------
        doc_snap = fs_db.collection("users").document(temp_uid).get()
        fs_exists = doc_snap.exists

        db_session = SessionLocal()
        db_rows = 0
        table_name = User.__tablename__
        try:
            db_rows = db_session.query(User).filter(User.firebase_uid == temp_uid).count()
        finally:
            db_session.close()

        step3_ok = fs_exists and db_rows == 1
        print(f"[*] Database check: table='{table_name}', matching_rows={db_rows}")

        results.append((
            f"3. DB Records Verification ({table_name}: {db_rows} row, Firestore: {fs_exists})",
            "PASS" if step3_ok else "FAIL",
            f"Firestore doc: {fs_exists}, Backend DB table '{table_name}': {db_rows} row",
        ))

        # -------------------------------------------------------------
        # STEP 4: REST API signInWithPassword & GET /profile (Unverified Email Allowed)
        # -------------------------------------------------------------
        signin_url = f"https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key={api_key}"
        signin_code, signin_resp = make_http_request(
            signin_url,
            method="POST",
            data={
                "email": temp_email,
                "password": temp_password,
                "returnSecureToken": True,
            },
        )

        new_id_token = signin_resp.get("idToken")
        profile_url = f"{backend_url}/api/v1/profile"
        get_code, profile_resp = make_http_request(
            profile_url,
            method="GET",
            headers={"Authorization": f"Bearer {new_id_token}"},
        )

        step4_ok = (
            signin_code == 200
            and get_code == 200
            and profile_resp.get("uid") == temp_uid
            and profile_resp.get("email_verified") is False
        )
        results.append((
            "4. GET /api/v1/profile with Unverified Email",
            "PASS" if step4_ok else "FAIL",
            f"HTTP {get_code} accepted unverified email (email_verified=False)",
        ))

    finally:
        # -------------------------------------------------------------
        # STEP 5: Cleanup temporary user, Firestore doc, and database row
        # -------------------------------------------------------------
        cleaned_fs = False
        cleaned_db = False
        cleaned_auth = False

        if temp_uid:
            try:
                fs_db.collection("users").document(temp_uid).delete()
                cleaned_fs = True
            except Exception as e:
                print(f"[!] Cleanup Firestore warning: {e}")

            try:
                db_session = SessionLocal()
                db_session.query(User).filter(User.firebase_uid == temp_uid).delete()
                db_session.commit()
                db_session.close()
                cleaned_db = True
            except Exception as e:
                print(f"[!] Cleanup Database warning: {e}")

            try:
                auth.delete_user(temp_uid)
                cleaned_auth = True
            except Exception as e:
                print(f"[!] Cleanup Firebase Auth warning: {e}")

        step5_ok = cleaned_fs and cleaned_db and cleaned_auth
        results.append((
            "5. Temporary Test Records Cleanup",
            "PASS" if step5_ok else "FAIL",
            f"Auth: {cleaned_auth}, Firestore: {cleaned_fs}, DB: {cleaned_db}",
        ))

    # Print Formatted PASS/FAIL Table
    print("\n" + "=" * 80)
    print(f"{'STEP / TEST CASE':<45} | {'STATUS':<8} | {'DETAILS'}")
    print("-" * 80)
    for test_name, status, details in results:
        print(f"{test_name:<45} | {status:<8} | {details}")
    print("=" * 80 + "\n")

    all_passed = all(status == "PASS" for _, status, _ in results)
    if all_passed:
        print("[SUCCESS] All registration & authentication verification checks PASSED.\n")
        sys.exit(0)
    else:
        print("[FAILURE] One or more verification checks failed.\n")
        sys.exit(1)


if __name__ == "__main__":
    main()
