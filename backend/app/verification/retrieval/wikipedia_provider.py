import urllib.parse
from typing import List, Optional

import httpx
from backend.app.core.logging import logger
from backend.app.verification.retrieval.base import global_retrieval_cache
from backend.app.verification.retrieval.models import Passage


class WikipediaProvider:
    provider_name = "wikipedia"

    def __init__(self, timeout: float = 10.0, client: Optional[httpx.AsyncClient] = None):
        self.timeout = timeout
        self.client = client
        self.api_url = "https://en.wikipedia.org/w/api.php"

    async def search(self, query: str, limit: int = 5) -> List[Passage]:
        cache_key = f"wiki:{query}:{limit}"
        cached = global_retrieval_cache.get(cache_key)
        if cached is not None:
            return cached

        params = {
            "action": "query",
            "list": "search",
            "srsearch": query,
            "srlimit": limit,
            "format": "json",
            "utf8": "1",
        }
        headers = {
            "User-Agent": "VERITAS-VerificationEngine/1.0 (https://veritas.ai; contact@veritas.ai)"
        }

        passages: List[Passage] = []

        try:
            if self.client:
                response = await self.client.get(
                    self.api_url, params=params, headers=headers, timeout=self.timeout
                )
            else:
                async with httpx.AsyncClient() as client:
                    response = await client.get(
                        self.api_url, params=params, headers=headers, timeout=self.timeout
                    )

            if response.status_code == 200:
                data = response.json()
                search_results = data.get("query", {}).get("search", [])

                for item in search_results:
                    title = item.get("title", "")
                    snippet = item.get("snippet", "")
                    # Clean HTML tags from MediaWiki snippet
                    clean_text = snippet.replace('<span class="searchmatch">', "").replace("</span>", "").replace("&quot;", '"')
                    encoded_title = urllib.parse.quote(title.replace(" ", "_"))
                    page_url = f"https://en.wikipedia.org/wiki/{encoded_title}"

                    if clean_text:
                        passages.append(
                            Passage(
                                source_name="Wikipedia",
                                title=title,
                                url=page_url,
                                text_passage=clean_text,
                                provider=self.provider_name,
                            )
                        )
            global_retrieval_cache.set(cache_key, passages)
            return passages
        except Exception as e:
            logger.warning(f"WikipediaProvider search failed for query '{query}': {e}")
            return []
