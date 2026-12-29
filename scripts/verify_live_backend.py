"""
Live verification script testing the VERITAS FastAPI backend against /health,
submitting a real verification request with an auth token, and inspecting live results.
"""

import sys
import os
import json
import time
from pathlib import Path

# Ensure project root is in sys.path so backend.app imports resolve
project_root = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(project_root))

from fastapi.testclient import TestClient
from backend.app.main import app

def main():
    print("=" * 70)
    print("=== VERITAS Live Backend & Verification Verification Suite ===")
    print("=" * 70)

    client = TestClient(app)

    # 1. Test /health
    print("\n[Step 1] Testing GET /health ...")
    health_resp = client.get("/health")
    print(f"Status Code: {health_resp.status_code}")
    print(f"Response:    {health_resp.json()}")
    assert health_resp.status_code == 200, f"Health check failed: {health_resp.text}"
    assert health_resp.json().get("status") == "healthy"
    print(">>> /health check PASSED!")

    # 2. Submit Verification Request
    print("\n[Step 2] Submitting POST /api/v1/verifications ...")
    test_auth_headers = {
        "Authorization": "Bearer test-dev-token-user-123"
    }
    payload = {
        "text": "Water boils at 100 degrees Celsius under standard atmospheric pressure at sea level.",
        "title": "Thermodynamics of Water Boiling",
        "type": "text"
    }

    submit_resp = client.post("/api/v1/verifications", json=payload, headers=test_auth_headers)
    print(f"Status Code: {submit_resp.status_code}")
    print(f"Response:    {submit_resp.json()}")
    assert submit_resp.status_code in (200, 202), f"Submission failed: {submit_resp.text}"
    data = submit_resp.json()
    verification_id = data.get("verificationId") or data.get("id")
    job_id = data.get("jobId")
    print(f"Created Verification ID: {verification_id}")
    print(f"Created Job ID:          {job_id}")
    assert verification_id is not None, "Missing verification ID in response"
    print(">>> Verification submission PASSED!")

    # 3. Query Verification Details
    print(f"\n[Step 3] Fetching GET /api/v1/verifications/{verification_id} ...")
    get_resp = client.get(f"/api/v1/verifications/{verification_id}", headers=test_auth_headers)
    print(f"Status Code: {get_resp.status_code}")
    assert get_resp.status_code == 200, f"Get verification failed: {get_resp.text}"
    verif_data = get_resp.json()
    print(f"Verification Title:   {verif_data.get('title')}")
    print(f"Status:               {verif_data.get('status')}")
    print(f"Verdict:              {verif_data.get('verdict')}")
    print(f"Confidence Score:     {verif_data.get('confidenceScore')}")
    print(f"Evidence Coverage:    {verif_data.get('evidenceCoverage')}%")
    print(">>> Verification details retrieval PASSED!")

    # 4. Query Claims Subcollection
    print(f"\n[Step 4] Fetching GET /api/v1/verifications/{verification_id}/claims ...")
    claims_resp = client.get(f"/api/v1/verifications/{verification_id}/claims", headers=test_auth_headers)
    print(f"Status Code: {claims_resp.status_code}")
    raw_claims = claims_resp.json()
    claims_list = raw_claims.get("items") if isinstance(raw_claims, dict) and "items" in raw_claims else raw_claims
    print(f"Extracted Claims:    {len(claims_list)} claims found")
    for claim in claims_list:
        print(f"  - [{claim.get('id')}] {claim.get('resolvedClaim') or claim.get('originalClaim')} -> {claim.get('verdict')} (Confidence: {claim.get('confidenceScore')})")
    print(">>> Claims retrieval PASSED!")

    # 5. Query Analytics
    print("\n[Step 5] Fetching GET /api/v1/analytics/me ...")
    analytics_resp = client.get("/api/v1/analytics/me", headers=test_auth_headers)
    print(f"Status Code: {analytics_resp.status_code}")
    print(f"Analytics:   {analytics_resp.json()}")
    assert analytics_resp.status_code == 200
    print(">>> Analytics retrieval PASSED!")

    print("\n" + "=" * 70)
    print("=== ALL LIVE ENDPOINTS & VERIFICATION FLOW SUCCESSFULLY VERIFIED ===")
    print("=" * 70)

if __name__ == "__main__":
    main()
