# Contributing to VERITAS

Thank you for your interest in contributing to **VERITAS**!

## Development Setup

1. **Backend (Python 3.11+)**:
   ```powershell
   python -m venv .venv
   .venv\Scripts\Activate.ps1
   pip install -r backend/requirements.txt
   Copy-Item .env.example .env
   $env:PYTHONPATH="."
   python -m alembic upgrade head
   python -m uvicorn backend.app.main:app --host 0.0.0.0 --port 8000
   ```

2. **Frontend (Flutter 3.x)**:
   ```powershell
   flutter pub get
   flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000
   ```

## Before Submitting a Pull Request

- Run backend tests: `$env:PYTHONPATH="."; python -m pytest backend/tests -q`
- Run Flutter static analysis: `flutter analyze --no-pub`
- Run Flutter tests: `flutter test --no-pub`
- Never commit `.env`, API keys, Firebase service account JSON files, keystores, or `.db` files.
- Never weaken SSRF, TLS, upload-size, or authentication checks.
