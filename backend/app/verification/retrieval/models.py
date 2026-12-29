from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class Passage(BaseModel):
    source_name: str = Field(..., description="Name of source domain or publication")
    title: str = Field(..., description="Title of the article, paper, or web page")
    url: str = Field(..., description="Authentic URL directly from provider response")
    published_date: Optional[datetime] = Field(None, description="Publication timestamp if available")
    text_passage: str = Field(..., description="Relevant text excerpt or abstract")
    provider: str = Field(..., description="Evidence provider identifier (e.g. wikipedia, openalex, crossref, pubmed, web)")
    score: Optional[float] = Field(None, description="Relevance retrieval score")
