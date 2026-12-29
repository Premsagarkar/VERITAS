from datetime import datetime
from typing import List, Optional

import httpx
from backend.app.core.logging import logger
from backend.app.verification.retrieval.base import global_retrieval_cache
from backend.app.verification.retrieval.models import Passage


class CrossrefProvider:
    provider_name = "crossref"

    def __init__(self, timeout: float = 10.0, client: Optional[httpx.AsyncClient] = None):
        self.timeout = timeout
        self.client = client
        self.api_url = "https://api.crossref.org/works"

    async def search(self, query: str, limit: int = 5) -> List[Passage]:
        cache_key = f"crossref:{query}:{limit}"
        cached = global_retrieval_cache.get(cache_key)
        if cached is not None:
            return cached

        params = {
            "query": query,
            "rows": limit,
            "mailto": "verification@veritas.ai",
        }
        headers = {
            "User-Agent": "VERITAS-VerificationEngine/1.0 (mailto:verification@veritas.ai)"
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
                items = data.get("message", {}).get("items", [])

                for item in items:
                    title_list = item.get("title", [])
                    title = title_list[0] if title_list else "Crossref Publication"

                    doi = item.get("DOI")
                    url = item.get("URL") or (f"https://doi.org/{doi}" if doi else "https://crossref.org")

                    container = item.get("container-title", [])
                    journal_name = container[0] if container else "Crossref Academic Index"

                    # Publication date
                    pub_date = None
                    date_parts = (
                        item.get("published-online", {}).get("date-parts", [])
                        or item.get("published-print", {}).get("date-parts", [])
                        or item.get("created", {}).get("date-parts", [])
                    )
                    if date_parts and len(date_parts[0]) >= 1:
                        try:
                            year = date_parts[0][0]
                            month = date_parts[0][1] if len(date_parts[0]) > 1 else 1
                            day = date_parts[0][2] if len(date_parts[0]) > 2 else 1
                            pub_date = datetime(year, month, day)
                        except Exception:
                            pub_date = None

                    abstract = item.get("abstract", "")
                    if abstract:
                        # Clean JATS XML tags if present
                        abstract = abstract.replace("<jats:p>", "").replace("</jats:p>", "")
                    passage_text = abstract if abstract else title

                    passages.append(
                        Passage(
                            source_name=journal_name,
                            title=title,
                            url=url,
                            published_date=pub_date,
                            text_passage=passage_text,
                            provider=self.provider_name,
                        )
                    )
            global_retrieval_cache.set(cache_key, passages)
            return passages
        except Exception as e:
            logger.warning(f"CrossrefProvider search failed for query '{query}': {e}")
            return []
