from pathlib import Path
from typing import List, Union

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

_BACKEND_ENV_PATH = Path(__file__).resolve().parents[2] / ".env"


class Settings(BaseSettings):
    ENV: str = "dev"  # dev | test | prod
    PROJECT_NAME: str = "VERITAS Backend"
    API_V1_STR: str = "/api/v1"
    # Default to SQLite for zero-configuration local development without Docker
    DATABASE_URL: str = "sqlite:///./veritas.db"
    FIREBASE_CREDENTIALS_PATH: str = ""
    FIREBASE_CREDENTIALS_JSON: str = ""
    FIREBASE_PROJECT_ID: str = "veritas-app"
    OPENAI_API_KEY: str = ""
    ANTHROPIC_API_KEY: str = ""
    GEMINI_API_KEY: str = ""
    GEMINI_MODEL: str = "gemini-2.5-flash"
    GROQ_API_KEY: str = ""
    GROQ_MODEL: str = "llama-3.3-70b-versatile"
    TAVILY_API_KEY: str = ""
    LLM_PROVIDER: str = "mock"  # openai | anthropic | gemini | groq | mock
    LLM_MIN_CALL_INTERVAL: str = ""
    LLM_CONCURRENCY: str = ""
    CORS_ORIGINS: Union[List[str], str] = ["*"]
    RATE_LIMIT_DEFAULT: str = "60/minute"
    LOG_LEVEL: str = "INFO"
    MAX_REQUEST_BODY_BYTES: int = 26_214_400  # 25 MB
    MAX_UPLOAD_BYTES: int = 15_728_640        # 15 MB

    @field_validator("DATABASE_URL", mode="before")
    @classmethod
    def normalize_database_url(cls, v: str) -> str:
        if isinstance(v, str) and v.startswith("postgres://"):
            return "postgresql://" + v[len("postgres://") :]
        return v

    @field_validator("CORS_ORIGINS", mode="before")
    @classmethod
    def assemble_cors_origins(cls, v: Union[str, List[str]]) -> List[str]:
        if isinstance(v, str) and not v.startswith("["):
            return [i.strip() for i in v.split(",") if i.strip()]
        elif isinstance(v, list):
            return v
        return ["*"]

    def validate_production_settings(self) -> List[str]:
        """Return non-secret configuration warnings for production readiness checks."""
        warnings: List[str] = []
        if not self.is_production:
            return warnings
        if self.DATABASE_URL.startswith("sqlite"):
            warnings.append("DATABASE_URL uses local SQLite; configure managed PostgreSQL for persistent production storage.")
        if self.CORS_ORIGINS == ["*"]:
            warnings.append("CORS_ORIGINS is wildcard '*'; restrict to trusted origins in production.")
        provider = (self.LLM_PROVIDER or "").lower()
        key_map = {
            "gemini": self.GEMINI_API_KEY,
            "openai": self.OPENAI_API_KEY,
            "anthropic": self.ANTHROPIC_API_KEY,
            "groq": self.GROQ_API_KEY,
        }
        if provider in key_map and not key_map[provider]:
            warnings.append(f"LLM_PROVIDER is '{provider}' but its API key is not configured.")
        if not (self.FIREBASE_CREDENTIALS_JSON or self.FIREBASE_CREDENTIALS_PATH):
            warnings.append("Neither FIREBASE_CREDENTIALS_JSON nor FIREBASE_CREDENTIALS_PATH is set.")
        return warnings

    @property
    def is_production(self) -> bool:
        return self.ENV.lower() in ("prod", "production")

    @property
    def is_testing(self) -> bool:
        return self.ENV.lower() in ("test", "testing")

    @property
    def is_development(self) -> bool:
        return self.ENV.lower() in ("dev", "development")

    model_config = SettingsConfigDict(
        env_file=(".env", str(_BACKEND_ENV_PATH)),
        env_file_encoding="utf-8",
        case_sensitive=True,
        extra="ignore",
    )


settings = Settings()
