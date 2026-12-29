import time
from typing import Dict, List, Optional, Protocol, Tuple

from backend.app.verification.retrieval.models import Passage


class EvidenceProvider(Protocol):
    provider_name: str

    async def search(self, query: str, limit: int = 5) -> List[Passage]:
        """Performs async retrieval query returning structured Passage items."""
        ...


class TTLCache:
    """In-memory cache with TTL expiration for evidence retrieval requests."""

    def __init__(self, default_ttl_seconds: int = 3600):
        self.default_ttl = default_ttl_seconds
        self._cache: Dict[str, Tuple[float, List[Passage]]] = {}

    def get(self, key: str) -> Optional[List[Passage]]:
        if key in self._cache:
            timestamp, ttl, data = self._cache[key]
            if time.time() - timestamp < ttl:
                return data
            else:
                del self._cache[key]
        return None

    def set(self, key: str, value: List[Passage], ttl: Optional[int] = None) -> None:
        entry_ttl = ttl if ttl is not None else self.default_ttl
        self._cache[key] = (time.time(), entry_ttl, value)

    def clear(self) -> None:
        self._cache.clear()


global_retrieval_cache = TTLCache()
