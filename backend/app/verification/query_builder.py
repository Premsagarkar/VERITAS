import re
from typing import List

from backend.app.verification.models import ExtractedClaim
from pydantic import BaseModel, Field


class QueryPair(BaseModel):
    claim_id: str
    direct_query: str
    support_queries: List[str] = Field(default_factory=list)
    contradiction_queries: List[str] = Field(default_factory=list)
    entity_queries: List[str] = Field(default_factory=list)

    @property
    def all_queries(self) -> List[str]:
        combined = [self.direct_query] + self.support_queries + self.contradiction_queries + self.entity_queries
        # Deduplicate preserving order
        seen = set()
        deduped = []
        for q in combined:
            if q and q not in seen:
                seen.add(q)
                deduped.append(q)
        return deduped


class QueryBuilder:
    def _extract_keywords(self, text: str) -> str:
        # Remove common punctuation and stopwords
        cleaned = re.sub(r"[^\w\s]", " ", text)
        words = cleaned.split()
        stopwords = {
            "the", "a", "an", "is", "are", "was", "were", "and", "or", "in",
            "on", "at", "to", "for", "with", "that", "this", "by", "from", "it"
        }
        keywords = [w for w in words if w.lower() not in stopwords and len(w) > 2]
        return " ".join(keywords[:8])

    def build_queries(self, claim: ExtractedClaim) -> QueryPair:
        target_text = claim.rewritten_claim or claim.original_claim
        target_clean = re.sub(r"[^\w\s\-\.]", " ", target_text).strip()
        keywords = self._extract_keywords(target_clean)

        # 1. Direct query
        direct = target_clean

        # 2. Supporting evidence queries
        support_queries = [
            f"{target_clean} evidence research",
            f"{target_clean} study data confirmed",
        ]

        # 3. Contradicting / Refutation counter queries
        # Strip universal quantifiers ("always", "all", "every", "exactly", "never") for cleaner factual search
        stripped_quant = re.sub(
            r"\b(always|never|all|every|only|exactly|100%)\b",
            "",
            target_clean,
            flags=re.IGNORECASE,
        )
        stripped_kw = self._extract_keywords(stripped_quant)
        contradiction_queries = [
            f"{stripped_kw} exceptions conditions" if stripped_kw else f"evidence against {target_clean}",
            f"{target_clean} false myth fact check",
            f"evidence against {target_clean}",
            f"{target_clean} criticism counter-evidence",
        ]

        # 4. Keyword / Entity queries
        entity_queries = []
        if keywords and keywords != target_clean:
            entity_queries.append(keywords)

        return QueryPair(
            claim_id=claim.id,
            direct_query=direct,
            support_queries=support_queries,
            contradiction_queries=contradiction_queries,
            entity_queries=entity_queries,
        )
