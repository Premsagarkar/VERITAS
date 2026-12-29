# VERITAS Specification ("Evidence you can verify")

## 1. Vision & Core Value Proposition
VERITAS is an advanced AI response verification system that analyzes text (AI-generated responses, articles, claims) claim-by-claim against retrieved evidence sources, evaluating each claim and labeling it:
- **SUPPORTED**: Clear and direct evidence corroborates the claim.
- **CONTRADICTED**: Retrieved evidence directly opposes or refutes the claim.
- **UNSUPPORTED**: Insufficient evidence to either support or contradict (Unsupported $\neq$ False).

## 2. Technical Stack
### Mobile App (Flutter)
- **Framework & UI**: Flutter (Dart), Material 3 design system, responsive layouts, Light/Dark/System themes.
- **State Management**: `flutter_riverpod`.
- **Navigation**: `go_router` with declarative routing and protected routes.
- **Networking**: `dio` with Firebase Auth token interceptor and retry/error handling.
- **Backend Services**: Firebase Auth, Cloud Firestore (user-facing docs, verifications, claims, sources), Firebase Messaging (push notifications for job completion).
- **Local Storage**: `shared_preferences`.
- **Background Tasks**: `workmanager` + `flutter_local_notifications`.
- **File & Sharing**: `share_plus`, `path_provider`, `open_filex` (PDF report export & sharing).

### Backend (Python FastAPI)
- **Framework**: Python 3.11+, FastAPI, Pydantic v2.
- **Database & ORM**: PostgreSQL, SQLAlchemy 2, Alembic (for jobs, audit logs, analytics).
- **Authentication**: `firebase-admin` verifying Firebase ID tokens (`Bearer <token>`). Resource ownership enforcement (users can only access their own records).
- **LLM Integration**: OpenAI/Compatible LLM API for:
  1. Claim extraction and decomposition.
  2. Entity & context resolution.
  3. Passage stance classification (supports, contradicts, neutral).
  4. Explanation writing.
- **Deterministic Verdict Engine**: Python modules that take extracted claims and classified passages, applying strict, unit-tested deterministic rules to compute verdicts and confidence scores (LLM never decides true/false or confidence numbers).
- **Testing & Quality**: `pytest`, `httpx`, `ruff`, `black`.

## 3. Architecture & Data Flow
1. **User Request**: User submits text/prompt and AI response (or URL/document) in Flutter app.
2. **Backend Job Initiation**: App calls FastAPI endpoint (`POST /api/v1/verifications`). Backend creates a verification job (PostgreSQL job status + Firestore document).
3. **Claim Extraction**: LLM extracts atomic claims from the text.
4. **Evidence Retrieval**: Backend queries search APIs / web search / vector store for relevant evidence passages.
5. **Stance Classification**: LLM classifies retrieved passages against each claim (supports, contradicts, neutral).
6. **Deterministic Verdict Engine**: Evaluates evidence support/contradiction rules to assign `SUPPORTED`, `CONTRADICTED`, or `UNSUPPORTED` along with a deterministic confidence score and explanations.
7. **Result Persistence & Sync**: Results are saved to Firestore and PostgreSQL. Real-time updates or polling notify the Flutter app.
8. **Reporting & Export**: App displays claim breakdown with verdict chips (Green, Red, Amber), citations, and allows exporting/sharing professional PDF verification reports.
