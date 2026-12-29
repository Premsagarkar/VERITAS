# ==============================================================================
# VERITAS Backend Startup Script (PowerShell)
# ==============================================================================
$ErrorActionPreference = "Stop"

Write-Host "=== Starting VERITAS Backend Server ===" -ForegroundColor Cyan

# Set PYTHONPATH to project root so 'backend.app...' imports resolve cleanly
$ProjectRoot = $PSScriptRoot
$env:PYTHONPATH = "$ProjectRoot;$env:PYTHONPATH"
Write-Host "PYTHONPATH set to: $ProjectRoot" -ForegroundColor Gray

# Run database migrations with Alembic from the root
Write-Host "Running database migrations (Alembic)..." -ForegroundColor Yellow
try {
    python -m alembic upgrade head
    Write-Host "Database schema is up to date." -ForegroundColor Green
} catch {
    Write-Host "Alembic upgrade warning: Continuing startup..." -ForegroundColor DarkYellow
}

$Port = if ($env:PORT) { $env:PORT } else { "8000" }
$HostAddr = if ($env:HOST) { $env:HOST } else { "0.0.0.0" }

Write-Host "Launching Uvicorn on http://${HostAddr}:${Port}..." -ForegroundColor Green
python -m uvicorn backend.app.main:app --host $HostAddr --port $Port --reload
