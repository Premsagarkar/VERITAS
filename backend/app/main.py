from contextlib import asynccontextmanager
import os

from backend.app.api.v1.endpoints.health import router as health_router
from backend.app.api.v1.router import api_router
from backend.app.core.config import settings
from backend.app.core.database import Base, engine
from backend.app.core.logging import logger
from backend.app.core.middleware import (
    RequestContextMiddleware,
    RequestSizeLimitMiddleware,
    SecurityHeadersMiddleware,
    register_exception_handlers,
)
from backend.app.core.rate_limit import limiter
from backend.app.services.citation_service import close_shared_http_client
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from slowapi import _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Startup: validate production configuration and initialize DB tables
    for warn in settings.validate_production_settings():
        logger.warning(f"Production config notice: {warn}")

    try:
        Base.metadata.create_all(bind=engine)
        logger.info("Database tables initialized successfully")
    except Exception as e:
        logger.error(f"Database initialization error: {e}")

    port = os.environ.get("PORT", "8000")
    if settings.is_production:
        logger.info(f"VERITAS Backend running in production mode on port {port}")
    else:
        try:
            import socket
            s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            s.connect(("8.8.8.8", 80))
            lan_ip = s.getsockname()[0]
            s.close()
            logger.info(f"VERITAS Backend LAN URL: http://{lan_ip}:{port}/health")
        except Exception:
            logger.info(f"VERITAS Backend listening on http://0.0.0.0:{port}/health")

    try:
        yield
    finally:
        # Graceful shutdown cleanup
        try:
            await close_shared_http_client()
        except Exception as e:
            logger.warning(f"Error closing shared HTTP client: {e}")
        try:
            if not settings.is_testing and ":memory:" not in settings.DATABASE_URL:
                engine.dispose()
        except Exception as e:
            logger.warning(f"Error disposing database engine: {e}")


def create_app() -> FastAPI:
    app = FastAPI(
        title=settings.PROJECT_NAME,
        version="1.0.0",
        openapi_url=f"{settings.API_V1_STR}/openapi.json",
        docs_url=None if settings.is_production else f"{settings.API_V1_STR}/docs",
        redoc_url=None if settings.is_production else f"{settings.API_V1_STR}/redoc",
        lifespan=lifespan,
    )

    # Attach slowapi rate limiter to app state
    app.state.limiter = limiter
    app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

    # CORS Middleware
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.CORS_ORIGINS,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
        expose_headers=["X-Request-ID"],
    )

    # Request Size Limit, Security Headers, and Request ID / Structured Logging Middleware
    app.add_middleware(RequestSizeLimitMiddleware)
    app.add_middleware(SecurityHeadersMiddleware)
    app.add_middleware(RequestContextMiddleware)

    # Global Exception Handlers for consistent schema
    register_exception_handlers(app)

    # Direct /health route (for load balancers & direct health checks)
    app.include_router(health_router, tags=["Health"])

    # API v1 routes (/api/v1/...)
    app.include_router(api_router, prefix=settings.API_V1_STR)

    return app


app = create_app()
