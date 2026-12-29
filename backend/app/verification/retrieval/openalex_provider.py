from datetime import datetime
from typing import Dict, List, Optional

import httpx
from backend.app.core.logging import logger
from backend.app.verification.retrieval.base import global_retrieval_cache
from backend.app.verification.retrieval.models import Passage


def reconstruct_abstract(inverted_index: Optional[Dict[str, List[int]]]) -> str:
    """Reconstructs text from OpenAlex abstract_inverted_index."""
    if not inverted_index or not isinstance(inverted_index, dict):
        return ""
    word_positions = []
    for word, positions in inverted_index.items():
        for pos in positions:
            word_positions.append((pos, word))
    word_positions.sort(key=lambda x: x[0])
    return " ".join(word for _, word in word_positions)


class OpenAlexProvider:
    provider_name = "openalex"

    def __init__(self, timeout: float = 10.0, client: Optional[httpx.AsyncClient] = None):
        self.timeout = timeout
        self.client = client
        self.api_url = "https://api.openalex.org/works"

    async def search(self, query: str, limit: int = 5) -> List[Passage]:
        cache_key = f"openalex:{query}:{limit}"
        cached = global_retrieval_cache.get(cache_key)
        if cached is not None:
            return cached

        params = {
            "search": query,
            "per_page": limit,
            "mailto": "verification@veritas.ai",
        }
        headers = {
            "User-Agent": "VERITAS-VerificationEngine/1.0 (https://veritas.ai; mailto:verification@veritas.ai)"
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
                results = data.get("results", [])

                for item in results:
                    title = item.get("display_name") or item.get("title") or "Scholarly Article"
                    doi = item.get("doi") or item.get("id") or "https://openalex.org"
                    pub_date_str = item.get("publication_date")

                    pub_date = None
                    if pub_date_str:
                        try:
                            pub_date = datetime.fromisoformat(pub_date_str)
                        except Exception:
                            pub_date = None

                    abstract = reconstruct_abstract(item.get("abstract_inverted_index"))
                    passage_text = abstract if abstract else title

                    # Extract primary host venue/journal name
                    source_venue = (
                        ((item.get("primary_location") or {}).get("source") or {})
                        .get("display_name")
                        or "OpenAlex Scholarly Index"
                    )

                    passages.append(
                        Passage(
                            source_name=source_venue,
                            title=title,
                            url=doi,
                            published_date=pub_date,
                            text_passage=passage_text,
                            provider=self.provider_name,
                        )
                    )
            global_retrieval_cache.set(cache_key, passages)
            return passages
        except Exception as e:
            logger.warning(f"OpenAlexProvider search failed for query '{query}': {e}")
            return []
