import asyncio
import time
from typing import List, Optional, Set, Tuple

import httpx
from backend.app.core.logging import logger
from backend.app.verification.retrieval.base import EvidenceProvider
from backend.app.verification.retrieval.crossref_provider import CrossrefProvider
from backend.app.verification.retrieval.models import Passage
from backend.app.verification.retrieval.openalex_provider import OpenAlexProvider
from backend.app.verification.retrieval.pubmed_provider import PubMedProvider
from backend.app.verification.retrieval.web_search_provider import WebSearchProvider
from backend.app.verification.retrieval.wikipedia_provider import WikipediaProvider


class RetrievalOrchestrator:
    def __init__(
        self,
        providers: Optional[List[EvidenceProvider]] = None,
        provider_timeout: float = 8.0,
        max_concurrent_queries: int = 3,
    ):
        self.provider_timeout = provider_timeout
        self._query_sem = asyncio.Semaphore(max(1, max_concurrent_queries))
        self._shared_client: Optional[httpx.AsyncClient] = None
        if providers is not None:
            self.providers = providers
        else:
            self._shared_client = httpx.AsyncClient(
                limits=httpx.Limits(max_connections=24, max_keepalive_connections=12),
                follow_redirects=True,
            )
            self.providers = [
                WikipediaProvider(timeout=provider_timeout, client=self._shared_client),
                OpenAlexProvider(timeout=provider_timeout, client=self._shared_client),
                CrossrefProvider(timeout=provider_timeout, client=self._shared_client),
                PubMedProvider(timeout=provider_timeout, client=self._shared_client),
                WebSearchProvider(timeout=provider_timeout, client=self._shared_client),
            ]

    async def _search_with_retry(self, provider, query: str, limit: int) -> Tuple[List[Passage], int]:
        pname = getattr(provider, "provider_name", getattr(provider, "name", type(provider).__name__))
        last_err: Optional[Exception] = None
        for attempt in range(2):
            t0 = time.perf_counter()
            try:
                res = await asyncio.wait_for(
                    provider.search(query, limit=limit),
                    timeout=self.provider_timeout + 0.5,
                )
                elapsed_ms = int((time.perf_counter() - t0) * 1000)
                logger.debug(f"Provider '{pname}' took {elapsed_ms}ms for query={query[:50]!r}")
                return res, elapsed_ms
            except asyncio.TimeoutError as e:
                last_err = e
                if attempt == 0:
                    await asyncio.sleep(0.25)
                    continue
                raise
        raise last_err or asyncio.TimeoutError()

    async def retrieve_for_query(
        self, query: str, limit_per_provider: int = 4
    ) -> Tuple[List[Passage], List[str]]:
        """
        Executes bounded-concurrency retrieval across all providers with shared
        connection pooling, per-provider timeout, retry, and failure isolation.
        Returns: (deduplicated_passages, warnings)
        """
        warnings: List[str] = []
        async with self._query_sem:
            tasks = [
                self._search_with_retry(provider, query, limit_per_provider)
                for provider in self.providers
            ]
            results = await asyncio.gather(*tasks, return_exceptions=True)

        all_passages: List[Passage] = []
        seen_urls: Set[str] = set()
        seen_fingerprints: Set[str] = set()

        for provider, item in zip(self.providers, results):
            if isinstance(item, Exception):
                pname = getattr(provider, "provider_name", getattr(provider, "name", type(provider).__name__))
                err_detail = str(item).strip() or type(item).__name__
                warning_msg = f"Evidence provider '{pname}' failed: {err_detail}"
                logger.warning(warning_msg)
                warnings.append(warning_msg)
            else:
                res, _ = item
                if isinstance(res, list):
                    for p in res:
                        if not p.url or p.url in seen_urls:
                            continue
                        fp = " ".join((p.text_passage or "").lower().split())[:140]
                        if fp and fp in seen_fingerprints:
                            continue
                        seen_urls.add(p.url)
                        if fp:
                            seen_fingerprints.add(fp)
                        all_passages.append(p)

        return all_passages, warnings
