#!/usr/bin/env bash
set -e

echo "=== VERITAS Backend Starting Up ==="
export PYTHONPATH="${PYTHONPATH:-/app}"

if [ -f "alembic.ini" ]; then
    echo "Running Alembic database migrations..."
    python -m alembic upgrade head || echo "Alembic upgrade warning: Continuing startup..."
fi

PORT="${PORT:-8000}"
WORKERS="${WORKERS:-2}"

echo "Starting Uvicorn production server on port ${PORT} with ${WORKERS} workers..."
exec python -m uvicorn backend.app.main:app \
    --host 0.0.0.0 \
    --port "${PORT}" \
    --workers "${WORKERS}" \
    --proxy-headers \
    --forwarded-allow-ips "*"
