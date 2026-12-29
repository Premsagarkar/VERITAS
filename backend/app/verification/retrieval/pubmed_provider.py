from datetime import datetime
from typing import List, Optional

import httpx
from backend.app.core.logging import logger
from backend.app.verification.retrieval.base import global_retrieval_cache
from backend.app.verification.retrieval.models import Passage


class PubMedProvider:
    provider_name = "pubmed"

    def __init__(self, timeout: float = 10.0, client: Optional[httpx.AsyncClient] = None):
        self.timeout = timeout
        self.client = client
        self.base_url = "https://eutils.ncbi.nlm.nih.gov/entrez/eutils"

    async def search(self, query: str, limit: int = 5) -> List[Passage]:
        cache_key = f"pubmed:{query}:{limit}"
        cached = global_retrieval_cache.get(cache_key)
        if cached is not None:
            return cached

        passages: List[Passage] = []

        try:
            # 1. ESearch for matching PMIDs
            esearch_url = f"{self.base_url}/esearch.fcgi"
            esearch_params = {
                "db": "pubmed",
                "term": query,
                "retmode": "json",
                "retmax": limit,
            }

            if self.client:
                res = await self.client.get(esearch_url, params=esearch_params, timeout=self.timeout)
            else:
                async with httpx.AsyncClient() as client:
                    res = await client.get(esearch_url, params=esearch_params, timeout=self.timeout)

            if res.status_code != 200:
                return []

            data = res.json()
            id_list = data.get("esearchresult", {}).get("idlist", [])
            if not id_list:
                return []

            # 2. ESummary for details
            esummary_url = f"{self.base_url}/esummary.fcgi"
            esummary_params = {
                "db": "pubmed",
                "id": ",".join(id_list),
                "retmode": "json",
            }

            if self.client:
                summary_res = await self.client.get(esummary_url, params=esummary_params, timeout=self.timeout)
            else:
                async with httpx.AsyncClient() as client:
                    summary_res = await client.get(esummary_url, params=esummary_params, timeout=self.timeout)

            if summary_res.status_code == 200:
                summary_data = summary_res.json().get("result", {})
                for pmid in id_list:
                    item = summary_data.get(pmid, {})
                    title = item.get("title", "PubMed Article")
                    journal = item.get("source", "NCBI PubMed")
                    pub_date_str = item.get("pubdate")

                    pub_date = None
                    if pub_date_str:
                        # Extract 4-digit year
                        import re
                        match = re.search(r"\b(19\d\d|20\d\d)\b", pub_date_str)
                        if match:
                            try:
                                pub_date = datetime(int(match.group(1)), 1, 1)
                            except Exception:
                                pub_date = None

                    url = f"https://pubmed.ncbi.nlm.nih.gov/{pmid}/"

                    passages.append(
                        Passage(
                            source_name=journal,
                            title=title,
                            url=url,
                            published_date=pub_date,
                            text_passage=title,
                            provider=self.provider_name,
                        )
                    )

            global_retrieval_cache.set(cache_key, passages)
            return passages
        except Exception as e:
            logger.warning(f"PubMedProvider search failed for query '{query}': {e}")
            return []
