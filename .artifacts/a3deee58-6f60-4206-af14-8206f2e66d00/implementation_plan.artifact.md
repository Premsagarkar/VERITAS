# Implementation Plan - VERITAS

VERITAS is an evidence-backed claim verification system featuring a FastAPI backend with a deterministic verification engine, PostgreSQL/Firestore data persistence, and a Flutter Material 3 mobile application.

## User Review Required

> [!IMPORTANT]
> - **Firebase & LLM API Keys**: To run backend verification and authentication, valid Firebase Admin SDK credentials / Firebase Auth configuration and an LLM API key (e.g. OpenAI API key) will be required in `.env`.
> - **Cross-Platform Target**: Mobile app targets Android (Flutter). Backend runs on Python FastAPI with PostgreSQL & SQLAlchemy.

## Open Questions
- None at this stage. All requirements align with `docs/SPEC.md`.

## Proposed Changes

### Backend (`backend/`)
- **[NEW]** `backend/requirements.txt`: Python dependencies (FastAPI, uvicorn, pydantic, sqlalchemy, alembic, firebase-admin, httpx, pytest, ruff, reportlab).
- **[NEW]** `backend/.env.example`: Template for environment variables (DATABASE_URL, FIREBASE_CREDENTIALS_PATH, OPENAI_API_KEY, etc.).
- **[NEW]** `backend/app/core/`: Configuration, security, database session management, and Firebase auth dependency.
- **[NEW]** `backend/app/models/`: SQLAlchemy models for jobs, audit logs, analytics.
- **[NEW]** `backend/app/schemas/`: Pydantic schemas for requests/responses.
- **[NEW]** `backend/app/verification/`: Deterministic verification engine (claim extraction, evidence retrieval, stance classification, deterministic verdict calculator).
- **[NEW]** `backend/app/api/`: FastAPI routers (`auth`, `verifications`, `reports`, `health`).
- **[NEW]** `backend/main.py`: FastAPI app entrypoint.
- **[NEW]** `backend/tests/`: Pytest test suite for verification engine and API endpoints.

### Flutter Mobile App (`flutter/` or root `lib/`, `pubspec.yaml`, etc.)
- **[NEW]** `pubspec.yaml`: Flutter dependencies (`flutter_riverpod`, `go_router`, `dio`, `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_messaging`, `shared_preferences`, `workmanager`, `flutter_local_notifications`, `share_plus`, `path_provider`, `open_filex`, `pdf`).
- **[NEW]** `lib/core/`: Constants, theme (Deep navy/indigo primary + teal accent, verdict colors), routing (`go_router`), network (`dio`), errors, utils.
- **[NEW]** `lib/shared/`: Shared widgets, models.
- **[NEW]** `lib/features/`: Feature modules (`auth`, `onboarding`, `dashboard`, `verification`, `history`, `reports`, `documents`, `profile`, `settings`).
- **[NEW]** `lib/main.dart`: App entrypoint with Riverpod ProviderScope and GoRouter initialization.

## Verification Plan

### Automated Tests
- Backend: Run pytest (`pytest backend/tests`) to test the verification engine logic and API endpoints.
- Flutter: Run `flutter analyze` and flutter test suite.

### Manual Verification
- Verify backend startup and API health endpoint.
- Verify Flutter app builds and navigates across screens with correct light/dark themes and verdict color coding.
