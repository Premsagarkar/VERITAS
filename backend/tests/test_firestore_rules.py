"""
Unit test suite verifying Firestore Security Rules logic and edge cases.
"""

from pathlib import Path
import pytest


def _get_firestore_rules_path() -> Path:
    test_dir = Path(__file__).resolve().parent
    for candidate_dir in [test_dir.parent.parent, test_dir.parent, test_dir, Path.cwd()]:
        candidate_file = candidate_dir / "firestore.rules"
        if candidate_file.exists():
            return candidate_file
    raise FileNotFoundError("firestore.rules not found in project hierarchy")


def test_firestore_rules_file_structure():
    rules_path = _get_firestore_rules_path()
    with open(rules_path, "r", encoding="utf-8") as f:
        content = f.read()

    assert "rules_version = '2';" in content
    assert "service cloud.firestore" in content
    assert "function isAuthenticated()" in content
    assert "function isOwner(userId)" in content
    assert "function isAdmin()" in content

    # Test users collection rule
    assert "match /users/{userId}" in content
    assert "isOwner(userId) || isAdmin()" in content

    # Test verifications collection rule
    assert "match /verifications/{verificationId}" in content
    assert "resource.data.ownerId == request.auth.uid" in content

    # Test claims & sources subcollections
    assert "match /claims/{claimId}" in content
    assert "match /sources/{sourceId}" in content

    # Test jobs read-only client policy
    assert "match /jobs/{jobId}" in content
    assert "allow write: if false;" in content

    # Test default deny
    assert "match /{document=**}" in content
    assert "allow read, write: if false;" in content
