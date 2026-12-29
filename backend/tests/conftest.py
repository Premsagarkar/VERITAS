import os
import sys
from pathlib import Path
from typing import Generator

import pytest
from fastapi.testclient import TestClient
from sqlalchemy.orm import Session, sessionmaker

# Ensure parent directory is in sys.path so 'backend.app...' imports work anywhere
current_dir = Path(__file__).resolve().parent
backend_dir = current_dir.parent
root_dir = backend_dir.parent
for p in [str(root_dir), str(backend_dir)]:
    if p not in sys.path:
        sys.path.insert(0, p)

# Set test environment before loading settings
os.environ["ENV"] = "test"
os.environ["DATABASE_URL"] = "sqlite:///:memory:"

from backend.app.core.database import Base, engine, get_db
from backend.app.core.security import AuthenticatedUser, get_current_user
from backend.app.main import app

test_engine = engine
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=test_engine)


@pytest.fixture(scope="session", autouse=True)
def setup_test_db():
    Base.metadata.create_all(bind=test_engine)
    yield
    Base.metadata.drop_all(bind=test_engine)


@pytest.fixture
def db_session() -> Generator[Session, None, None]:
    connection = test_engine.connect()
    transaction = connection.begin()
    session = TestingSessionLocal(bind=connection)

    yield session

    session.close()
    transaction.rollback()
    connection.close()


@pytest.fixture
def client(db_session: Session) -> Generator[TestClient, None, None]:
    def override_get_db():
        yield db_session

    app.dependency_overrides[get_db] = override_get_db

    with TestClient(app) as test_client:
        yield test_client

    app.dependency_overrides.clear()


@pytest.fixture
def test_user() -> AuthenticatedUser:
    return AuthenticatedUser(
        uid="test-user-123",
        email="testuser@veritas.ai",
        email_verified=True,
        claims={"name": "Test User"},
        is_admin=False,
    )


@pytest.fixture
def admin_user() -> AuthenticatedUser:
    return AuthenticatedUser(
        uid="admin-user-999",
        email="admin@veritas.ai",
        email_verified=True,
        claims={"name": "Admin User", "admin": True},
        is_admin=True,
    )


@pytest.fixture
def unverified_user() -> AuthenticatedUser:
    return AuthenticatedUser(
        uid="unverified-user-456",
        email="unverified@veritas.ai",
        email_verified=False,
        claims={"name": "Unverified User"},
        is_admin=False,
    )


@pytest.fixture
def auth_client(client: TestClient, test_user: AuthenticatedUser) -> TestClient:
    app.dependency_overrides[get_current_user] = lambda: test_user
    return client
