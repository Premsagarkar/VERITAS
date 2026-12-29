import base64
import threading
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional, Tuple

import firebase_admin
from backend.app.core.config import settings
from backend.app.core.logging import logger
from firebase_admin import firestore


def utc_iso_now() -> str:
    return datetime.now(timezone.utc).isoformat()


class FirestoreService:
    """
    Service for managing Cloud Firestore documents:
    - verifications/{id} (root documents with ownerId)
      - verifications/{id}/claims/{claimId} (subcollection)
      - verifications/{id}/sources/{sourceId} (subcollection)
    - jobs/{jobId} (mirrored job status for real-time app listeners)

    Includes full in-memory fallback support for testing and offline development.
    """

    _instance = None
    _lock = threading.Lock()

    # In-memory storage structures for test/dev/offline modes
    _memory_verifications: Dict[str, Dict[str, Any]] = {}
    _memory_claims: Dict[str, Dict[str, Dict[str, Any]]] = {}  # {verification_id: {claim_id: doc}}
    _memory_sources: Dict[str, Dict[str, Dict[str, Any]]] = {}  # {verification_id: {source_id: doc}}
    _memory_jobs: Dict[str, Dict[str, Any]] = {}
    _memory_users: Dict[str, Dict[str, Any]] = {}

    def __init__(self):
        self._client = None
        if not settings.is_testing and firebase_admin._apps:
            try:
                self._client = firestore.client()
            except Exception as e:
                logger.warning(f"Firestore client could not be initialized, using in-memory store: {e}")

    @classmethod
    def get_instance(cls) -> "FirestoreService":
        with cls._lock:
            if cls._instance is None:
                cls._instance = cls()
            return cls._instance

    @classmethod
    def reset_in_memory_store(cls):
        """Clears in-memory store (used for test isolation)."""
        with cls._lock:
            cls._memory_verifications.clear()
            cls._memory_claims.clear()
            cls._memory_sources.clear()
            cls._memory_jobs.clear()
            cls._memory_users.clear()

    # -------------------------------------------------------------------------
    # Users
    # -------------------------------------------------------------------------
    def create_user(self, user_id: str, data: Dict[str, Any]) -> Dict[str, Any]:
        data.setdefault("userId", user_id)
        data.setdefault("createdAt", utc_iso_now())
        data.setdefault("updatedAt", utc_iso_now())

        if self._client is not None:
            try:
                self._client.collection("users").document(user_id).set(data, merge=True)
            except Exception as e:
                logger.error(f"Failed to write user to Firestore: {e}")

        with self._lock:
            self._memory_users[user_id] = dict(data)
        return data

    def get_user(self, user_id: str) -> Optional[Dict[str, Any]]:
        if self._client is not None:
            try:
                doc = self._client.collection("users").document(user_id).get()
                if doc.exists:
                    return doc.to_dict()
            except Exception as e:
                logger.error(f"Failed to get user from Firestore: {e}")

        with self._lock:
            if user_id in self._memory_users:
                return dict(self._memory_users[user_id])
        return None

    def update_user(self, user_id: str, updates: Dict[str, Any]) -> Optional[Dict[str, Any]]:
        updates["updatedAt"] = utc_iso_now()

        if self._client is not None:
            try:
                self._client.collection("users").document(user_id).set(updates, merge=True)
            except Exception as e:
                logger.error(f"Failed to update user in Firestore: {e}")

        with self._lock:
            if user_id in self._memory_users:
                self._memory_users[user_id].update(updates)
                return dict(self._memory_users[user_id])
            else:
                self._memory_users[user_id] = dict(updates)
                return dict(updates)

    def delete_user(self, user_id: str) -> bool:
        if self._client is not None:
            try:
                self._client.collection("users").document(user_id).delete()
            except Exception as e:
                logger.error(f"Failed to delete user in Firestore: {e}")

        with self._lock:
            self._memory_users.pop(user_id, None)
        return True

    # -------------------------------------------------------------------------
    # Jobs
    # -------------------------------------------------------------------------
    def create_job(self, job_data: Dict[str, Any]) -> Dict[str, Any]:
        job_id = job_data["jobId"]
        job_data.setdefault("createdAt", utc_iso_now())
        job_data.setdefault("updatedAt", utc_iso_now())

        if self._client is not None:
            try:
                self._client.collection("jobs").document(job_id).set(job_data)
            except Exception as e:
                logger.error(f"Failed to write job to Firestore: {e}")

        # Always maintain memory cache
        with self._lock:
            self._memory_jobs[job_id] = dict(job_data)
        return job_data

    def update_job(self, job_id: str, updates: Dict[str, Any]) -> Optional[Dict[str, Any]]:
        updates["updatedAt"] = utc_iso_now()

        if self._client is not None:
            try:
                self._client.collection("jobs").document(job_id).set(updates, merge=True)
            except Exception as e:
                logger.error(f"Failed to update job in Firestore: {e}")

        with self._lock:
            if job_id in self._memory_jobs:
                self._memory_jobs[job_id].update(updates)
                return dict(self._memory_jobs[job_id])
        return None

    def get_job(self, job_id: str, owner_id: Optional[str] = None) -> Optional[Dict[str, Any]]:
        if self._client is not None:
            try:
                doc = self._client.collection("jobs").document(job_id).get()
                if doc.exists:
                    data = doc.to_dict()
                    if owner_id is None or data.get("ownerId") == owner_id:
                        return data
                    return None
            except Exception as e:
                logger.error(f"Failed to read job from Firestore: {e}")

        with self._lock:
            data = self._memory_jobs.get(job_id)
            if data:
                if owner_id is None or data.get("ownerId") == owner_id:
                    return dict(data)
        return None

    # -------------------------------------------------------------------------
    # Verifications
    # -------------------------------------------------------------------------
    def create_verification(self, doc_data: Dict[str, Any]) -> Dict[str, Any]:
        v_id = doc_data["id"]
        doc_data.setdefault("createdAt", utc_iso_now())
        doc_data.setdefault("updatedAt", utc_iso_now())
        doc_data.setdefault("status", "QUEUED")
        doc_data.setdefault("type", "text")
        doc_data.setdefault("saved", False)

        if self._client is not None:
            try:
                self._client.collection("verifications").document(v_id).set(doc_data)
            except Exception as e:
                logger.error(f"Failed to create verification in Firestore: {e}")

        with self._lock:
            self._memory_verifications[v_id] = dict(doc_data)
        return doc_data

    def update_verification(self, verification_id: str, updates: Dict[str, Any]) -> Optional[Dict[str, Any]]:
        updates["updatedAt"] = utc_iso_now()

        if self._client is not None:
            try:
                self._client.collection("verifications").document(verification_id).set(updates, merge=True)
            except Exception as e:
                logger.error(f"Failed to update verification in Firestore: {e}")

        with self._lock:
            if verification_id in self._memory_verifications:
                self._memory_verifications[verification_id].update(updates)
                return dict(self._memory_verifications[verification_id])
        return None

    def get_verification(self, verification_id: str, owner_id: str) -> Optional[Dict[str, Any]]:
        """Returns verification only if owned by owner_id (ownership enforcement)."""
        if self._client is not None:
            try:
                doc = self._client.collection("verifications").document(verification_id).get()
                if doc.exists:
                    data = doc.to_dict()
                    if data.get("ownerId") == owner_id:
                        return data
                    return None
            except Exception as e:
                logger.error(f"Failed to get verification from Firestore: {e}")

        with self._lock:
            data = self._memory_verifications.get(verification_id)
            if data and data.get("ownerId") == owner_id:
                return dict(data)
        return None

    def list_verifications(
        self,
        owner_id: str,
        limit: int = 20,
        cursor: Optional[str] = None,
        q: Optional[str] = None,
        verdict: Optional[str] = None,
        type: Optional[str] = None,
        status: Optional[str] = None,
        from_date: Optional[str] = None,
        to_date: Optional[str] = None,
        saved_only: bool = False,
    ) -> Tuple[List[Dict[str, Any]], Optional[str], bool, int]:
        """
        Retrieves filtered verifications for the owner with cursor pagination.
        """
        with self._lock:
            matching = [
                dict(v) for v in self._memory_verifications.values()
                if v.get("ownerId") == owner_id
            ]

        if not matching and self._client is not None:
            try:
                docs = (
                    self._client.collection("verifications")
                    .where("ownerId", "==", owner_id)
                    .stream()
                )
                matching = [d.to_dict() for d in docs if d.exists]
                if matching:
                    with self._lock:
                        for item in matching:
                            vid = item.get("id")
                            if vid and vid not in self._memory_verifications:
                                self._memory_verifications[vid] = dict(item)
            except Exception as e:
                logger.error(f"Failed to list verifications from Firestore: {e}")

        # Apply filters
        if saved_only:
            matching = [v for v in matching if v.get("saved") is True]

        if verdict:
            verdict_upper = verdict.strip().upper()
            matching = [v for v in matching if (v.get("verdict") or "").upper() == verdict_upper]

        if type:
            type_lower = type.strip().lower()
            matching = [v for v in matching if (v.get("type") or "text").lower() == type_lower]

        if status:
            status_upper = status.strip().upper()
            matching = [v for v in matching if (v.get("status") or "").upper() == status_upper]

        if q:
            q_lower = q.strip().lower()
            matching = [
                v for v in matching
                if q_lower in (v.get("text") or "").lower() or q_lower in (v.get("title") or "").lower()
            ]

        if from_date:
            matching = [v for v in matching if (v.get("createdAt") or "") >= from_date]

        if to_date:
            matching = [v for v in matching if (v.get("createdAt") or "") <= to_date]

        # Sort descending by createdAt
        matching.sort(key=lambda x: x.get("createdAt", ""), reverse=True)
        total = len(matching)

        # Cursor parsing (offset or timestamp-based)
        start_idx = 0
        if cursor:
            try:
                decoded = base64.b64decode(cursor.encode()).decode()
                start_idx = int(decoded)
            except Exception:
                start_idx = 0

        end_idx = start_idx + limit
        page_items = matching[start_idx:end_idx]
        has_more = end_idx < total
        next_cursor = base64.b64encode(str(end_idx).encode()).decode() if has_more else None

        return page_items, next_cursor, has_more, total

    def get_user_analytics(self, owner_id: str) -> Dict[str, Any]:
        """Computes verification statistics, claims, and percentages for the user."""
        with self._lock:
            user_verifs = [
                dict(v) for v in self._memory_verifications.values()
                if v.get("ownerId") == owner_id
            ]

        total_verifications = len(user_verifs)
        supported_claims = sum(v.get("supportedCount", 0) for v in user_verifs)
        contradicted_claims = sum(v.get("contradictedCount", 0) for v in user_verifs)
        unsupported_claims = sum(v.get("unsupportedCount", 0) for v in user_verifs)
        total_claims = supported_claims + contradicted_claims + unsupported_claims

        supported_pct = round((supported_claims / total_claims * 100.0), 1) if total_claims > 0 else 0.0
        contradicted_pct = round((contradicted_claims / total_claims * 100.0), 1) if total_claims > 0 else 0.0
        unsupported_pct = round((unsupported_claims / total_claims * 100.0), 1) if total_claims > 0 else 0.0

        documents_verified = sum(1 for v in user_verifs if (v.get("type") or "text").lower() in ("document", "pdf", "docx"))
        saved_reports = sum(1 for v in user_verifs if v.get("saved") is True)

        return {
            "totalVerifications": total_verifications,
            "totalClaimsVerified": total_claims,
            "supportedCount": supported_claims,
            "contradictedCount": contradicted_claims,
            "unsupportedCount": unsupported_claims,
            "supportedPercentage": supported_pct,
            "contradictedPercentage": contradicted_pct,
            "unsupportedPercentage": unsupported_pct,
            "documentsVerified": documents_verified,
            "savedReportsCount": saved_reports,
        }

    def delete_verification(self, verification_id: str, owner_id: str) -> bool:
        """
        Permanently deletes verification document and all its subcollections.
        """
        existing = self.get_verification(verification_id, owner_id)
        if not existing:
            return False

        if self._client is not None:
            try:
                doc_ref = self._client.collection("verifications").document(verification_id)
                # Delete claims subcollection
                for c in doc_ref.collection("claims").stream():
                    c.reference.delete()
                # Delete sources subcollection
                for s in doc_ref.collection("sources").stream():
                    s.reference.delete()
                # Delete root
                doc_ref.delete()
            except Exception as e:
                logger.error(f"Failed to cascade delete in Firestore: {e}")

        with self._lock:
            self._memory_verifications.pop(verification_id, None)
            self._memory_claims.pop(verification_id, None)
            self._memory_sources.pop(verification_id, None)

        return True

    def set_saved(self, verification_id: str, owner_id: str, saved: bool) -> bool:
        v = self.get_verification(verification_id, owner_id)
        if not v:
            return False

        self.update_verification(verification_id, {"saved": saved})
        return True

    # -------------------------------------------------------------------------
    # Subcollections: Claims & Sources
    # -------------------------------------------------------------------------
    def add_claim(self, verification_id: str, claim_data: Dict[str, Any]):
        claim_id = claim_data["id"]
        claim_data.setdefault("verificationId", verification_id)
        claim_data.setdefault("createdAt", utc_iso_now())

        if self._client is not None:
            try:
                (
                    self._client.collection("verifications")
                    .document(verification_id)
                    .collection("claims")
                    .document(claim_id)
                    .set(claim_data)
                )
            except Exception as e:
                logger.error(f"Failed to add claim to Firestore: {e}")

        with self._lock:
            self._memory_claims.setdefault(verification_id, {})[claim_id] = dict(claim_data)

    def list_claims(self, verification_id: str, owner_id: str) -> List[Dict[str, Any]]:
        v = self.get_verification(verification_id, owner_id)
        if not v:
            return []

        if self._client is not None:
            try:
                docs = (
                    self._client.collection("verifications")
                    .document(verification_id)
                    .collection("claims")
                    .stream()
                )
                return [d.to_dict() for d in docs]
            except Exception as e:
                logger.error(f"Failed to list claims from Firestore: {e}")

        with self._lock:
            claims_dict = self._memory_claims.get(verification_id, {})
            return [dict(c) for c in claims_dict.values()]

    def add_source(self, verification_id: str, source_data: Dict[str, Any]):
        source_id = source_data["id"]
        source_data.setdefault("verificationId", verification_id)
        source_data.setdefault("createdAt", utc_iso_now())

        if self._client is not None:
            try:
                (
                    self._client.collection("verifications")
                    .document(verification_id)
                    .collection("sources")
                    .document(source_id)
                    .set(source_data)
                )
            except Exception as e:
                logger.error(f"Failed to add source to Firestore: {e}")

        with self._lock:
            self._memory_sources.setdefault(verification_id, {})[source_id] = dict(source_data)

    def list_sources(
        self,
        verification_id: str,
        owner_id: str,
        limit: int = 10,
        cursor: Optional[str] = None,
    ) -> Tuple[List[Dict[str, Any]], Optional[str], bool, int]:
        v = self.get_verification(verification_id, owner_id)
        if not v:
            return [], None, False, 0

        with self._lock:
            sources_dict = self._memory_sources.get(verification_id, {})
            sources = [dict(s) for s in sources_dict.values()]

        # Sort sources by quality / authority
        sources.sort(key=lambda s: (s.get("qualityScore", 0.0), s.get("authorityScore", 0.0)), reverse=True)
        total = len(sources)

        start_idx = 0
        if cursor:
            try:
                start_idx = int(base64.b64decode(cursor.encode()).decode())
            except Exception:
                start_idx = 0

        end_idx = start_idx + limit
        page_items = sources[start_idx:end_idx]
        has_more = end_idx < total
        next_cursor = base64.b64encode(str(end_idx).encode()).decode() if has_more else None

        return page_items, next_cursor, has_more, total
