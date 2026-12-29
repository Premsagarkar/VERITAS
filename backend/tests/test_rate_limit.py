from backend.app.core.rate_limit import limiter
from backend.app.main import app
from fastapi import APIRouter, Request
from fastapi.testclient import TestClient

test_rate_router = APIRouter()


@test_rate_router.get("/test-limited-route")
@limiter.limit("3/minute")
async def limited_endpoint(request: Request):
    return {"status": "ok"}


app.include_router(test_rate_router)


def test_rate_limit_exceeded_returns_429(client: TestClient):
    # Make 3 successful calls
    for _ in range(3):
        res = client.get("/test-limited-route")
        assert res.status_code == 200

    # 4th call exceeds limit -> 429
    res_exceeded = client.get("/test-limited-route")
    assert res_exceeded.status_code == 429
    data = res_exceeded.json()
    assert "error" in data
    assert data["error"]["code"] == "RATE_LIMIT_EXCEEDED"
    assert "Rate limit exceeded" in data["error"]["message"]
