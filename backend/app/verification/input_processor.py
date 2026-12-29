import re
import unicodedata
from typing import Protocol

from backend.app.verification.models import ProcessedInput


class InputProcessorProtocol(Protocol):
    def process(self, text: str) -> ProcessedInput:
        """Validates, normalizes, and analyzes input text."""
        ...


class InputProcessor:
    def __init__(self, min_length: int = 5, max_length: int = 50000):
        self.min_length = min_length
        self.max_length = max_length

    def normalize_unicode(self, text: str) -> str:
        # Standard NFKC normalization
        normalized = unicodedata.normalize("NFKC", text)

        # Smart quotes and dashes normalization
        char_map = {
            "\u2018": "'",
            "\u2019": "'",
            "\u201c": '"',
            "\u201d": '"',
            "\u2014": " -- ",
            "\u2013": "-",
            "\u00a0": " ",
            "\u2026": "...",
        }
        for orig, replacement in char_map.items():
            normalized = normalized.replace(orig, replacement)

        return normalized

    def normalize_whitespace(self, text: str) -> str:
        # Normalize CRLF and CR to LF
        text = text.replace("\r\n", "\n").replace("\r", "\n")

        # Normalize multiple horizontal whitespaces to a single space
        text = re.sub(r"[ \t]+", " ", text)

        # Limit excessive newlines to double newline
        text = re.sub(r"\n{3,}", "\n\n", text)

        return text.strip()

    def detect_language(self, text: str) -> str:
        """Lightweight language detector based on character ranges and common markers."""
        if not text:
            return "en"

        # Check non-Latin scripts first
        if re.search(r"[\u0900-\u097F]", text):
            return "hi"  # Devanagari / Hindi
        if re.search(r"[\u4E00-\u9FFF]", text):
            return "zh"  # Chinese
        if re.search(r"[\u0600-\u06FF]", text):
            return "ar"  # Arabic
        if re.search(r"[\u0400-\u04FF]", text):
            return "ru"  # Cyrillic / Russian

        # Basic Latin stopwords heuristic
        text_lower = text.lower()
        words = set(re.findall(r"\b\w+\b", text_lower))

        es_markers = {"el", "la", "de", "que", "y", "en", "un", "por", "para", "con"}
        fr_markers = {"le", "la", "de", "et", "un", "une", "dans", "pour", "avec", "est"}
        de_markers = {"der", "die", "das", "und", "in", "den", "von", "zu", "mit", "ist"}

        if len(words.intersection(es_markers)) >= 3:
            return "es"
        if len(words.intersection(fr_markers)) >= 3:
            return "fr"
        if len(words.intersection(de_markers)) >= 3:
            return "de"

        return "en"

    def process(self, text: str) -> ProcessedInput:
        if text is None:
            raise ValueError("Input text cannot be None")

        raw_text = text
        normalized = self.normalize_unicode(raw_text)
        normalized = self.normalize_whitespace(normalized)

        if len(normalized) < self.min_length:
            raise ValueError(
                f"Input text too short ({len(normalized)} chars). Minimum required is {self.min_length}."
            )

        if len(normalized) > self.max_length:
            raise ValueError(
                f"Input text exceeds maximum allowed limit of {self.max_length} characters (length: {len(normalized)})."
            )

        lang = self.detect_language(normalized)
        words = re.findall(r"\b\w+\b", normalized)

        return ProcessedInput(
            raw_text=raw_text,
            normalized_text=normalized,
            language=lang,
            char_count=len(normalized),
            word_count=len(words),
        )
