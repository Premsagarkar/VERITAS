import json
import logging
import re
import sys
from datetime import datetime, timezone
from typing import Any, Dict

# Regex patterns to sanitize sensitive values
SENSITIVE_PATTERNS = [
    (re.compile(r"(Bearer\s+)[A-Za-z0-9\-\._~\+\/]+=*", re.IGNORECASE), r"\1[REDACTED]"),
    (re.compile(r'("(?:password|token|secret|apiKey|authorization)"\s*:\s*")([^"]+)(")', re.IGNORECASE), r'\1[REDACTED]\3'),
    (re.compile(r"\b(?:sk-proj-|sk-ant-|tvly-|gsk_|AQ\.Ab)[A-Za-z0-9\-\._]+"), "[REDACTED_API_KEY]"),
]


def sanitize_log_message(msg: str) -> str:
    if not isinstance(msg, str):
        return str(msg)
    sanitized = msg
    for pattern, replacement in SENSITIVE_PATTERNS:
        sanitized = pattern.sub(replacement, sanitized)
    return sanitized


class StructuredJsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        log_obj: Dict[str, Any] = {
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "level": record.levelname,
            "logger": record.name,
            "message": sanitize_log_message(record.getMessage()),
        }

        # Include structured fields if provided in extra
        for field in [
            "request_id",
            "endpoint",
            "method",
            "status_code",
            "duration_ms",
            "error_category",
            "user_id",
            "ip_address",
        ]:
            if hasattr(record, field):
                val = getattr(record, field)
                if val is not None:
                    log_obj[field] = val

        if record.exc_info:
            log_obj["exception"] = self.formatException(record.exc_info)

        return json.dumps(log_obj)


def setup_logging(log_level: str = "INFO") -> logging.Logger:
    logger = logging.getLogger("veritas")
    logger.setLevel(getattr(logging, log_level.upper(), logging.INFO))

    # Remove existing handlers
    logger.handlers.clear()

    handler = logging.StreamHandler(sys.stdout)
    handler.setFormatter(StructuredJsonFormatter())
    logger.addHandler(handler)
    logger.propagate = False

    return logger


logger = setup_logging()
