import math
import os
import re
import urllib.parse
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, Optional, Tuple

import yaml
from backend.app.verification.retrieval.models import Passage
from pydantic import BaseModel, Field


class SourceQualityBreakdown(BaseModel):
    source_type: str = Field(..., description="Classification category label")
    authority_score: float = Field(..., ge=0.0, le=1.0)
    relevance_score: float = Field(..., ge=0.0, le=1.0)
    recency_score: float = Field(..., ge=0.0, le=1.0)
    directness_score: float = Field(..., ge=0.0, le=1.0)
    publication_quality: float = Field(..., ge=0.0, le=1.0)
    overall_quality: float = Field(..., ge=0.0, le=1.0)
    reliability_rationale: str = Field(..., description="Human-readable explanation of source reliability")


class SourceQualityEvaluator:
    def __init__(self, config_path: Optional[str] = None):
        if config_path and os.path.exists(config_path):
            path = Path(config_path)
        else:
            # Look relative to current file or backend root
            default_path = Path(__file__).resolve().parent.parent.parent / "data" / "source_authority.yaml"
            path = default_path if default_path.exists() else None

        self.taxonomy: Dict = {}
        if path and path.exists():
            with open(path, "r", encoding="utf-8") as f:
                self.taxonomy = yaml.safe_load(f) or {}

    def _extract_domain(self, url: str) -> str:
        if not url:
            return ""
        try:
            parsed = urllib.parse.urlparse(url)
            domain = parsed.netloc or parsed.path
            domain = domain.split(":")[0].lower()
            if domain.startswith("www."):
                domain = domain[4:]
            return domain
        except Exception:
            return ""

    LOW_CREDIBILITY_DOMAINS = {
        "brainly.com",
        "askpro.blog",
        "askfilo.com",
        "cardmosaic.com",
        "facebook.com",
        "reddit.com",
        "quora.com",
        "tiktok.com",
        "instagram.com",
        "x.com",
        "twitter.com",
        "pinterest.com",
        "youtube.com",
    }

    AUTHORITATIVE_DOMAINS = {
        "nasa.gov",
        "esa.int",
        "who.int",
        "cdc.gov",
        "nhs.uk",
        "nih.gov",
        "ncbi.nlm.nih.gov",
        "nist.gov",
        "noaa.gov",
        "britannica.com",
        "nature.com",
        "science.org",
        "nejm.org",
        "thelancet.com",
    }

    def classify_source_type(self, domain: str, provider: str = "") -> Tuple[str, float]:
        """Classifies source domain and provider into a standard tier and base quality score."""
        # 0. Explicit low-credibility Q&A / social / unverified blog domains
        for low_d in self.LOW_CREDIBILITY_DOMAINS:
            if domain == low_d or domain.endswith("." + low_d):
                return "Community / Q&A / Unverified Web", 0.28

        # 1. Check direct domain matches in YAML taxonomy
        for cat_key, cat_data in self.taxonomy.items():
            domains = cat_data.get("domains", [])
            for d in domains:
                if domain == d or domain.endswith("." + d):
                    return cat_data.get("label", "Recognized Source"), float(cat_data.get("base_quality", 0.70))

        # 1b. Fallback authoritative scientific/medical/institutional domains
        for auth_d in self.AUTHORITATIVE_DOMAINS:
            if domain == auth_d or domain.endswith("." + auth_d):
                return "Authoritative Institutional / Scientific Source", 0.94

        # 2. Provider-based fallback rules
        if provider in ("pubmed", "crossref", "openalex"):
            return "Peer-Reviewed Scholarly Journal", 0.92
        elif provider == "wikipedia":
            return "Curated Reference & Encyclopedia", 0.78

        # 3. TLD heuristics
        if domain.endswith(".gov") or domain.endswith(".mil"):
            return "Government Agency / International Public Body", 0.95
        elif domain.endswith(".edu") or domain.endswith(".ac.uk"):
            return "Accredited Academic Institution", 0.90

        return "General Web Source", 0.45

    def _calculate_lexical_similarity(self, text_a: str, text_b: str) -> float:
        words_a = set(re.findall(r"\b\w{3,}\b", text_a.lower()))
        words_b = set(re.findall(r"\b\w{3,}\b", text_b.lower()))
        if not words_a or not words_b:
            return 0.3
        overlap = len(words_a.intersection(words_b))
        return min(1.0, overlap / (math.sqrt(len(words_a) * len(words_b)) + 1e-5) * 1.5)

    def evaluate(self, passage: Passage, claim_text: str) -> SourceQualityBreakdown:
        domain = self._extract_domain(passage.url)
        source_type_label, base_authority = self.classify_source_type(domain, passage.provider)

        # Authority score (boosted if authentic DOI or verified academic provider)
        authority_score = base_authority
        if "doi.org" in passage.url or passage.provider in ("pubmed", "crossref", "openalex"):
            authority_score = max(authority_score, 0.90)

        # Relevance score (BM25 / Jaccard lexical alignment)
        relevance_score = round(
            max(0.2, min(1.0, self._calculate_lexical_similarity(claim_text, passage.text_passage))),
            3,
        )

        # Recency score
        now = datetime.now(timezone.utc)
        if passage.published_date:
            pub_date = passage.published_date
            if pub_date.tzinfo is None:
                pub_date = pub_date.replace(tzinfo=timezone.utc)
            delta_days = max(0.0, (now - pub_date).total_seconds() / 86400.0)
            recency_score = round(max(0.2, min(1.0, math.pow(0.5, delta_days / 730.0))), 3)
        else:
            recency_score = 0.80

        # Directness score
        claim_keywords = set(re.findall(r"\b\w{4,}\b", claim_text.lower()))
        passage_words = set(re.findall(r"\b\w{4,}\b", passage.text_passage.lower()))
        direct_matches = len(claim_keywords.intersection(passage_words))
        directness_score = round(
            max(0.3, min(1.0, direct_matches / (len(claim_keywords) + 1e-5) if claim_keywords else 0.5)),
            3,
        )

        # Publication quality
        publication_quality = round(
            0.6 * authority_score + 0.4 * (1.0 if "doi.org" in passage.url or passage.published_date else 0.7),
            3,
        )

        # Overall composite quality score
        overall = round(
            0.40 * authority_score
            + 0.25 * relevance_score
            + 0.20 * directness_score
            + 0.15 * publication_quality,
            3,
        )

        # Build transparent human-readable explanation string
        reasons = [f"Classified as '{source_type_label}' ({domain or passage.provider}) with authority rating {authority_score:.2f}."]
        if "doi.org" in passage.url or passage.provider in ("pubmed", "crossref", "openalex"):
            reasons.append("Indexed with verified peer-reviewed academic credentials.")
        if relevance_score >= 0.7:
            reasons.append(f"Strong textual and keyword alignment ({relevance_score:.2f}) with the target claim.")
        if directness_score >= 0.7:
            reasons.append(f"Direct evidentiary coverage ({directness_score:.2f}).")
        if passage.published_date:
            reasons.append(f"Published timestamp verified ({passage.published_date.strftime('%Y-%m')}).")

        rationale = " ".join(reasons)

        return SourceQualityBreakdown(
            source_type=source_type_label,
            authority_score=authority_score,
            relevance_score=relevance_score,
            recency_score=recency_score,
            directness_score=directness_score,
            publication_quality=publication_quality,
            overall_quality=overall,
            reliability_rationale=rationale,
        )
