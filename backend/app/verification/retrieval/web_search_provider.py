import os
from typing import List, Optional

import httpx
from backend.app.core.config import settings
from backend.app.core.logging import logger
from backend.app.verification.retrieval.base import global_retrieval_cache
from backend.app.verification.retrieval.models import Passage


class WebSearchProvider:
    provider_name = "web_search"

    def __init__(self, timeout: float = 10.0, client: Optional[httpx.AsyncClient] = None):
        self.timeout = timeout
        self.client = client
        self.tavily_key = os.getenv("TAVILY_API_KEY") or settings.TAVILY_API_KEY
        self.brave_key = os.getenv("BRAVE_API_KEY", "")

    async def search(self, query: str, limit: int = 5) -> List[Passage]:
        # Skip gracefully if no search API key is provided
        if not self.tavily_key and not self.brave_key:
            logger.info("No web search API key (Tavily/Brave) configured; skipping web search gracefully.")
            return []

        cache_key = f"web:{query}:{limit}"
        cached = global_retrieval_cache.get(cache_key)
        if cached is not None:
            return cached

        passages: List[Passage] = []

        try:
            if self.tavily_key:
                passages = await self._search_tavily(query, limit)
            elif self.brave_key:
                passages = await self._search_brave(query, limit)

            global_retrieval_cache.set(cache_key, passages)
            return passages
        except Exception as e:
            logger.warning(f"WebSearchProvider search failed for '{query}': {e}")
            return []

    async def _search_tavily(self, query: str, limit: int) -> List[Passage]:
        url = "https://api.tavily.com/search"
        payload = {
            "api_key": self.tavily_key,
            "query": query,
            "max_results": limit,
            "search_depth": "basic",
            "include_answer": False,
        }

        if self.client:
            res = await self.client.post(url, json=payload, timeout=self.timeout)
        else:
            async with httpx.AsyncClient() as client:
                res = await client.post(url, json=payload, timeout=self.timeout)

        passages = []
        if res.status_code == 200:
            data = res.json()
            for r in data.get("results", []):
                passages.append(
                    Passage(
                        source_name=r.get("title", "Web Source"),
                        title=r.get("title", "Web Result"),
                        url=r.get("url", "https://tavily.com"),
                        text_passage=r.get("content", ""),
                        provider=self.provider_name,
                    )
                )
        return passages

    async def _search_brave(self, query: str, limit: int) -> List[Passage]:
        url = "https://api.search.brave.com/res/v1/web/search"
        headers = {
            "Accept": "application/json",
            "X-Subscription-Token": self.brave_key,
        }
        params = {"q": query, "count": limit}

        if self.client:
            res = await self.client.get(url, headers=headers, params=params, timeout=self.timeout)
        else:
            async with httpx.AsyncClient() as client:
                res = await client.get(url, headers=headers, params=params, timeout=self.timeout)

        passages = []
        if res.status_code == 200:
            data = res.json()
            for r in data.get("web", {}).get("results", []):
                passages.append(
                    Passage(
                        source_name=r.get("title", "Web Source"),
                        title=r.get("title", "Brave Result"),
                        url=r.get("url", "https://brave.com"),
                        text_passage=r.get("description", ""),
                        provider=self.provider_name,
                    )
                )
        return passages
