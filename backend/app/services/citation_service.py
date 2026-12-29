import asyncio
import html as html_lib
import io
import ipaddress
import json
import re
import socket
import xml.etree.ElementTree as ET
from typing import Any, Dict, List, Optional, Tuple
from urllib.parse import urljoin, urlparse

import httpx
import pypdf
from backend.app.core.logging import logger
from backend.app.schemas.citation import CitationVerdictEnum, CitationVerifyResponse
from backend.app.verification.comparator import LLMPassageComparator
from backend.app.verification.llm.factory import get_llm_provider
from backend.app.verification.models import ExtractedClaim, StanceEnum
from backend.app.verification.retrieval.models import Passage

# Regex patterns
DOI_PATTERN = re.compile(r"(?:doi\.org/|doi:\s*|^)(10\.\d{4,9}/[-._;()/:A-Z0-9]+)", re.IGNORECASE)
URL_PATTERN = re.compile(r"^https?://[^\s/$.?#].[^\s]*$", re.IGNORECASE)
RFC_PATTERN = re.compile(r"\bRFC\s*[-#:]?\s*(\d{3,5})\b", re.IGNORECASE)
ARXIV_PATTERN = re.compile(r"\barXiv:\s*(\d{4}\.\d{4,5}(?:v\d+)?)\b", re.IGNORECASE)
PMID_PATTERN = re.compile(r"\bPMID:\s*(\d{5,10})\b", re.IGNORECASE)
HTML_TITLE_RE = re.compile(r"<title[^>]*>(.*?)</title>", re.IGNORECASE | re.DOTALL)
CANONICAL_RE = re.compile(
    r'<link[^>]+rel=["\']canonical["\'][^>]+href=["\']([^"\']+)["\']',
    re.IGNORECASE,
)

# Blocked IP ranges for SSRF protection
BLOCKED_NETWORKS = [
    ipaddress.ip_network("0.0.0.0/8"),
    ipaddress.ip_network("10.0.0.0/8"),
    ipaddress.ip_network("100.64.0.0/10"),
    ipaddress.ip_network("127.0.0.0/8"),
    ipaddress.ip_network("169.254.0.0/16"),
    ipaddress.ip_network("172.16.0.0/12"),
    ipaddress.ip_network("192.0.0.0/24"),
    ipaddress.ip_network("192.0.2.0/24"),
    ipaddress.ip_network("192.168.0.0/16"),
    ipaddress.ip_network("198.18.0.0/15"),
    ipaddress.ip_network("198.51.100.0/24"),
    ipaddress.ip_network("203.0.113.0/24"),
    ipaddress.ip_network("224.0.0.0/4"),
    ipaddress.ip_network("240.0.0.0/4"),
    ipaddress.ip_network("255.255.255.255/32"),
    # IPv6
    ipaddress.ip_network("::/128"),
    ipaddress.ip_network("::1/128"),
    ipaddress.ip_network("::ffff:0:0/96"),
    ipaddress.ip_network("100::/64"),
    ipaddress.ip_network("2001:db8::/32"),
    ipaddress.ip_network("fc00::/7"),
    ipaddress.ip_network("fe80::/10"),
    ipaddress.ip_network("ff00::/8"),
]

BLOCKED_HOSTNAMES = {
    "localhost",
    "metadata.google.internal",
    "169.254.169.254",
    "instance-data",
}

PAYWALL_MARKERS = (
    "subscribe to read",
    "subscription required",
    "sign in to access",
    "purchase this article",
    "buy this article",
    "get access to the full version",
    "already a subscriber",
)

BOT_CHALLENGE_MARKERS = (
    "cf-browser-verification",
    "/cdn-cgi/challenge-platform",
    "just a moment...",
    "checking your browser before accessing",
    "attention required! | cloudflare",
    "g-recaptcha",
    "recaptcha/api.js",
    "hcaptcha.com",
    "h-captcha",
    "verify you are human",
    "are you a robot",
    "enable javascript and cookies to continue",
    "pardon our interruption",
    "access to this page has been denied",
    "please complete the security check",
)

AUTH_REQUIRED_MARKERS = (
    "sign in to continue",
    "log in to continue",
    "authentication required",
    "please log in to view",
    "institutional login required",
)

_SHARED_HTTP_CLIENT: Optional[httpx.AsyncClient] = None


def get_shared_http_client() -> httpx.AsyncClient:
    """Returns a pooled httpx.AsyncClient for connection reuse across Phase 4 requests."""
    global _SHARED_HTTP_CLIENT
    if _SHARED_HTTP_CLIENT is None or _SHARED_HTTP_CLIENT.is_closed:
        _SHARED_HTTP_CLIENT = httpx.AsyncClient(
            timeout=10.0,
            follow_redirects=False,
            limits=httpx.Limits(max_connections=20, max_keepalive_connections=10),
        )
    return _SHARED_HTTP_CLIENT


async def close_shared_http_client() -> None:
    """Gracefully closes the shared httpx.AsyncClient during application shutdown."""
    global _SHARED_HTTP_CLIENT
    if _SHARED_HTTP_CLIENT is not None and not _SHARED_HTTP_CLIENT.is_closed:
        await _SHARED_HTTP_CLIENT.aclose()
        _SHARED_HTTP_CLIENT = None


NAT64_WELL_KNOWN_NET = ipaddress.ip_network("64:ff9b::/96")
NAT64_LOCAL_USE_NET = ipaddress.ip_network("64:ff9b:1::/48")


def extract_nat64_ipv4(ip: ipaddress.IPv6Address) -> Optional[ipaddress.IPv4Address]:
    """
    Detects RFC 6052 / RFC 8215 NAT64 IPv4-embedded IPv6 addresses and extracts
    the embedded IPv4 address for security validation.
    """
    ip_int = int(ip)
    if ip in NAT64_WELL_KNOWN_NET:
        return ipaddress.IPv4Address(ip_int & 0xFFFFFFFF)
    if ip in NAT64_LOCAL_USE_NET:
        # /96 suffix form (bits 48..95 are 0)
        if (ip_int >> 32) & 0xFFFFFFFFFFFF == 0:
            return ipaddress.IPv4Address(ip_int & 0xFFFFFFFF)
        # /64 form (bits 64..71 u-octet == 0, bits 104..127 suffix == 0)
        if ((ip_int >> 56) & 0xFF) == 0 and (ip_int & 0xFFFFFF) == 0:
            return ipaddress.IPv4Address((ip_int >> 24) & 0xFFFFFFFF)
    return None


def is_ip_blocked(ip_str: str) -> bool:
    """
    Checks if an IP address is private, loopback, link-local, multicast, or reserved.
    For recognized NAT64 IPv6 addresses (e.g. 64:ff9b::/96), extracts the embedded
    IPv4 address and validates it against the complete IPv4 blocked-address rules.
    """
    try:
        ip = ipaddress.ip_address(ip_str.split("%")[0])
        if isinstance(ip, ipaddress.IPv6Address):
            if ip.ipv4_mapped:
                ip = ip.ipv4_mapped
            else:
                nat64_v4 = extract_nat64_ipv4(ip)
                if nat64_v4 is not None:
                    ip = nat64_v4

        if (
            ip.is_private
            or ip.is_loopback
            or ip.is_link_local
            or ip.is_multicast
            or ip.is_reserved
            or ip.is_unspecified
        ):
            return True
        for net in BLOCKED_NETWORKS:
            if ip in net:
                return True
        return False
    except ValueError:
        return True


def resolve_and_validate_host(hostname: str, port: int = 443) -> Tuple[bool, str, str, List[str]]:
    """
    Dynamically resolves DNS for hostname (IPv4 + IPv6) and validates every resolved IP
    against blocked private/loopback/link-local/reserved ranges.
    Returns (allowed, status_code, error_message, validated_ips).
    """
    if not hostname:
        return False, "SSRF_BLOCKED", "Missing hostname.", []
    h_low = hostname.lower().strip(".")
    if h_low in BLOCKED_HOSTNAMES or h_low.endswith((".local", ".internal", ".localhost")):
        return False, "SSRF_BLOCKED", f"SSRF Blocked: Access to restricted hostname '{hostname}' is not permitted.", []

    try:
        ip_obj = ipaddress.ip_address(h_low)
        # Unwrap IPv4-mapped IPv6
        if isinstance(ip_obj, ipaddress.IPv6Address) and ip_obj.ipv4_mapped:
            ip_obj = ip_obj.ipv4_mapped
        if is_ip_blocked(str(ip_obj)):
            return False, "SSRF_BLOCKED", f"SSRF Blocked: Access to blocked IP address '{hostname}' is not permitted.", []
        return True, "OK", "", [str(ip_obj)]
    except ValueError:
        pass

    try:
        addr_info = socket.getaddrinfo(hostname, port, type=socket.SOCK_STREAM)
        if not addr_info:
            return False, "DNS_RESOLUTION_FAILED", f"DNS resolution returned no records for '{hostname}'.", []
        v4_ips: List[str] = []
        v6_ips: List[str] = []
        for entry in addr_info:
            raw_ip = entry[4][0].split("%")[0]
            try:
                ip_obj = ipaddress.ip_address(raw_ip)
                if isinstance(ip_obj, ipaddress.IPv6Address) and ip_obj.ipv4_mapped:
                    ip_obj = ip_obj.ipv4_mapped
                ip_norm = str(ip_obj)
            except ValueError:
                return False, "SSRF_BLOCKED", f"Invalid resolved IP '{raw_ip}' for '{hostname}'.", []

            if is_ip_blocked(ip_norm):
                return False, "SSRF_BLOCKED", f"SSRF Blocked: '{hostname}' resolved to restricted IP '{ip_norm}'.", []
            if isinstance(ip_obj, ipaddress.IPv4Address):
                if ip_norm not in v4_ips:
                    v4_ips.append(ip_norm)
            else:
                if ip_norm not in v6_ips:
                    v6_ips.append(ip_norm)
        validated = v4_ips + v6_ips
        if not validated:
            return False, "DNS_RESOLUTION_FAILED", f"No usable IP addresses resolved for '{hostname}'.", []
        return True, "OK", "", validated
    except (socket.gaierror, socket.error, UnicodeError) as e:
        return False, "DNS_RESOLUTION_FAILED", f"DNS resolution failed for '{hostname}': {e}", []


def is_host_allowed(hostname: str) -> bool:
    """Resolves DNS and validates that all resolved IPs are safe from SSRF."""
    ok, _, _, _ = resolve_and_validate_host(hostname)
    return ok


def extract_structured_html_metadata(html_content: str) -> str:
    """Extracts JSON-LD articleBody/description and academic/OG meta descriptions before stripping scripts."""
    parts: List[str] = []
    # 1. JSON-LD blocks
    for m in re.finditer(
        r'<script[^>]+type=["\']application/ld\+json["\'][^>]*>([\s\S]*?)</script>',
        html_content,
        re.IGNORECASE,
    ):
        raw_json = m.group(1).strip()
        if not raw_json:
            continue
        try:
            import json
            obj = json.loads(raw_json)
            stack = obj if isinstance(obj, list) else [obj]
            while stack:
                cur = stack.pop(0)
                if isinstance(cur, dict):
                    for key in ("articleBody", "description", "abstract", "headline"):
                        val = cur.get(key)
                        if isinstance(val, str) and len(val.strip()) > 20:
                            parts.append(html_lib.unescape(val.strip()))
                    for v in cur.values():
                        if isinstance(v, (dict, list)):
                            stack.append(v)
                elif isinstance(cur, list):
                    stack.extend(cur)
        except Exception:
            pass

    # 2. Meta description / citation_abstract / DC.Description / og:description
    for meta_pat in (
        r'<meta[^>]+(?:name|property)=["\'](?:citation_abstract|dc\.description|description|og:description)["\'][^>]+content=["\']([^"\']+)["\']',
        r'<meta[^>]+content=["\']([^"\']+)["\'][^>]+(?:name|property)=["\'](?:citation_abstract|dc\.description|description|og:description)["\']',
    ):
        for mm in re.finditer(meta_pat, html_content, re.IGNORECASE):
            val = html_lib.unescape(re.sub(r"\s+", " ", mm.group(1)).strip())
            if len(val) > 25 and val not in parts:
                parts.append(val)

    return "\n".join(parts)


def extract_clean_text_from_html(html_content: str) -> str:
    """
    Extracts main article text, tables, and structured metadata (JSON-LD + OpenGraph/citation meta)
    from HTML using lxml.html, stripping navigation, cookie banners, ads, and scripts.
    """
    meta_text = extract_structured_html_metadata(html_content)
    clean = ""
    try:
        from lxml import html as lxml_html

        doc = lxml_html.fromstring(html_content)
        # Remove noisy/non-content elements
        for el in doc.xpath("//script|//style|//noscript|//svg|//iframe|//nav|//header|//footer|//aside|//form"):
            parent = el.getparent()
            if parent is not None:
                parent.remove(el)
        for el in doc.xpath(
            "//*[contains(translate(@class,'ABCDEFGHIJKLMNOPQRSTUVWXYZ','abcdefghijklmnopqrstuvwxyz'),'cookie')"
            " or contains(translate(@id,'ABCDEFGHIJKLMNOPQRSTUVWXYZ','abcdefghijklmnopqrstuvwxyz'),'cookie')"
            " or contains(translate(@class,'ABCDEFGHIJKLMNOPQRSTUVWXYZ','abcdefghijklmnopqrstuvwxyz'),'banner')"
            " or contains(translate(@class,'ABCDEFGHIJKLMNOPQRSTUVWXYZ','abcdefghijklmnopqrstuvwxyz'),'advertisement')"
            " or contains(translate(@class,'ABCDEFGHIJKLMNOPQRSTUVWXYZ','abcdefghijklmnopqrstuvwxyz'),'sidebar')]"
        ):
            parent = el.getparent()
            if parent is not None:
                parent.remove(el)

        # Prefer <article>, <main>, or [role="main"] when substantial
        main_nodes = doc.xpath("//article | //main | //*[@role='main']")
        target_node = None
        for node in main_nodes:
            txt = re.sub(r"\s+", " ", node.text_content() or "").strip()
            if len(txt) >= 120:
                target_node = node
                break
        if target_node is None:
            bodies = doc.xpath("//body")
            target_node = bodies[0] if bodies else doc
        clean = re.sub(r"\s+", " ", target_node.text_content() or "").strip()
    except Exception:
        clean = re.sub(r"<(script|style|noscript|svg|iframe)[^>]*>[\s\S]*?</\1>", " ", html_content, flags=re.IGNORECASE)
        clean = re.sub(r"<[^>]+>", " ", clean)
        clean = html_lib.unescape(clean)
        clean = re.sub(r"\s+", " ", clean).strip()

    if meta_text and meta_text.lower()[:40] not in clean.lower():
        if len(clean) < 200:
            clean = f"{meta_text}\n\n{clean}".strip()
        else:
            clean = f"{clean}\n\n{meta_text}".strip()
    return clean


def _normalize_ws(text: str) -> str:
    return re.sub(r"\s+", " ", (text or "")).strip().lower()


_TEMPORAL_YEAR_RE = re.compile(r"\b(?:1\d{3}|20\d{2})\b")
_TEMPORAL_DATE_RE = re.compile(
    r"\b(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|"
    r"sep(?:tember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\s+\d{1,2}(?:,\s*\d{4})?\b|"
    r"\b\d{4}-\d{2}-\d{2}\b|\b(?:1\d{3}|20\d{2})\b",
    re.IGNORECASE,
)
_TEMPORAL_CUE_WORDS = {
    "year", "date", "when", "occurred", "occur", "happened", "founded", "established",
    "born", "died", "published", "landed", "landing", "launched", "launch", "since",
    "until", "during", "century", "decade", "era", "period",
}
_STOPWORDS = {
    "the", "and", "for", "that", "this", "with", "from", "were", "was", "are", "have",
    "has", "had", "into", "about", "over", "under", "first", "occurred", "in", "on", "at",
}


def _word_roots(text: str) -> set[str]:
    words = re.findall(r"\b[a-z]{4,}\b", (text or "").lower())
    roots = set()
    for w in words:
        if w in _STOPWORDS:
            continue
        roots.add(w)
        if len(w) >= 6:
            roots.add(w[:5])
        elif len(w) >= 5:
            roots.add(w[:4])
    return roots


def _select_relevant_passages(claim: str, source_text: str, max_chars: int = 5500) -> Tuple[str, List[str]]:
    """
    Scores overlapping chunks of source_text against claim keywords and root terms,
    and ensures lead/metadata context plus date-bearing passages are preserved for
    temporal claims so conflicting or corroborating dates are never truncated away.
    Returns (combined_passage_for_llm, top_passages_list).
    """
    clean = re.sub(r"\s+", " ", source_text).strip()
    if len(clean) <= max_chars:
        chunks = [c.strip() for c in re.split(r"(?<=[.!?])\s+", clean) if len(c.strip()) > 25]
        return clean, chunks[:3] if chunks else ([clean] if clean else [])

    claim_low = claim.lower()
    claim_words = set(re.findall(r"\b\w{4,}\b", claim_low)) - _STOPWORDS
    claim_roots = _word_roots(claim)
    is_temporal_claim = bool(
        _TEMPORAL_DATE_RE.search(claim_low)
        or any(cw in claim_words for cw in _TEMPORAL_CUE_WORDS)
    )

    sentences = re.split(r"(?<=[.!?])\s+", clean)
    windows: List[Tuple[float, bool, int, str]] = []
    step = 3
    win_size = 6
    for i in range(0, max(1, len(sentences)), step):
        seg = " ".join(sentences[i : i + win_size]).strip()
        if not seg:
            continue
        seg_low = seg.lower()
        seg_words = set(re.findall(r"\b\w{4,}\b", seg_low))
        seg_roots = _word_roots(seg)
        exact_hits = len(claim_words.intersection(seg_words))
        root_hits = len(claim_roots.intersection(seg_roots))
        has_date = bool(_TEMPORAL_DATE_RE.search(seg))
        score = exact_hits * 2.0 + root_hits * 0.75
        if is_temporal_claim and has_date and (exact_hits > 0 or root_hits > 0):
            score += 3.5
        windows.append((score, has_date, i, seg))

    windows.sort(key=lambda x: x[0], reverse=True)
    selected: List[str] = []
    total_len = 0

    def _add_seg(seg: str) -> bool:
        nonlocal total_len
        if not seg or seg in selected:
            return False
        if total_len + len(seg) > max_chars and selected:
            return False
        selected.append(seg)
        total_len += len(seg) + 2
        return True

    # For temporal claims, always preserve lead summary + top date-bearing relevant windows
    if is_temporal_claim:
        lead_seg = " ".join(sentences[:5]).strip()
        if lead_seg and len(lead_seg) <= 1200:
            _add_seg(lead_seg)
        date_windows = [w for w in windows if w[1] and w[0] > 0]
        for _, _, _, seg in date_windows[:2]:
            _add_seg(seg)

    for _, _, _, seg in windows:
        if len(selected) >= 6:
            break
        _add_seg(seg)

    return "\n\n".join(selected), selected[:3]


def _parse_retry_after(header_val: Optional[str], default: float = 0.5, max_wait: float = 3.0) -> float:
    """Parse numeric Retry-After seconds safely, bounded to [0.1, max_wait]."""
    if not header_val:
        return min(default, max_wait)
    try:
        secs = float(header_val.strip())
        return max(0.1, min(secs, max_wait))
    except ValueError:
        return min(default, max_wait)


def _extract_pdf_text_with_fallback(raw_bytes: bytes, max_pages: int = 15) -> Tuple[Optional[str], bool, Optional[str]]:
    """
    Extract text from PDF bytes using pypdf first, falling back to pdfplumber
    if pypdf yields no selectable text or fails.
    Returns (extracted_text_or_none, is_encrypted, error_message_or_none).
    """
    pypdf_err: Optional[str] = None
    try:
        reader = pypdf.PdfReader(io.BytesIO(raw_bytes))
        if reader.is_encrypted:
            return None, True, "PDF source is encrypted and cannot be read."
        pdf_text = "\n\n".join(
            (p.extract_text() or "").strip() for p in reader.pages[:max_pages]
        ).strip()
        if pdf_text:
            return pdf_text, False, None
    except Exception as exc:
        pypdf_err = str(exc)

    # Fallback: pdfplumber
    try:
        import pdfplumber  # type: ignore

        with pdfplumber.open(io.BytesIO(raw_bytes)) as pdf:
            plumber_text = "\n\n".join(
                (p.extract_text() or "").strip() for p in pdf.pages[:max_pages]
            ).strip()
            if plumber_text:
                return plumber_text, False, None
    except Exception as plumber_err:
        err_detail = pypdf_err or str(plumber_err)
        return None, False, f"Failed to parse PDF URL: {err_detail}"

    if pypdf_err:
        return None, False, f"Failed to parse PDF URL: {pypdf_err}"
    return None, False, "PDF yielded no selectable text."


class CitationService:
    def __init__(self, comparator: Optional[LLMPassageComparator] = None):
        self.comparator = comparator or LLMPassageComparator(get_llm_provider())

    async def fetch_url_safely(
        self,
        url: str,
        max_redirects: int = 4,
        max_bytes: int = 5 * 1024 * 1024,
    ) -> Tuple[bool, str, Optional[str]]:
        """Backward-compatible wrapper returning (success, text_or_error, final_url)."""
        res = await self.fetch_url_detailed(url, max_redirects=max_redirects, max_bytes=max_bytes)
        return res["success"], res["textOrError"], res["finalUrl"]

    async def fetch_url_detailed(
        self,
        url: str,
        max_redirects: int = 4,
        max_bytes: int = 5 * 1024 * 1024,
    ) -> Dict[str, Any]:
        """
        Safely fetches content from a URL with SSRF protection, redirect validation,
        size limits, PDF support, HTML title/canonical extraction, and paywall/JS detection.
        """
        parsed = urlparse(url.strip())
        if parsed.scheme.lower() not in ("http", "https") or not parsed.netloc:
            return {
                "success": False,
                "textOrError": "Blocked: Only valid HTTP and HTTPS URLs are permitted.",
                "finalUrl": None,
                "title": None,
                "canonicalUrl": None,
                "accessStatus": "UNAVAILABLE",
                "detailedStatus": "SOURCE_UNAVAILABLE",
                "isSsrfBlocked": False,
            }
        if parsed.username or parsed.password:
            return {
                "success": False,
                "textOrError": "Blocked: URLs containing embedded credentials are not permitted.",
                "finalUrl": None,
                "title": None,
                "canonicalUrl": None,
                "accessStatus": "UNAVAILABLE",
                "detailedStatus": "SSRF_BLOCKED",
                "isSsrfBlocked": True,
            }

        current_url = url.strip()
        base_headers = {
            "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36 VERITAS/1.0",
            "Accept": "text/html,application/xhtml+xml,application/pdf,application/xml;q=0.9,*/*;q=0.8",
            "Accept-Language": "en-US,en;q=0.9",
        }

        for _ in range(max_redirects + 1):
            parsed_current = urlparse(current_url)
            scheme = parsed_current.scheme.lower()
            if scheme not in ("http", "https"):
                return {
                    "success": False,
                    "textOrError": "SSRF Blocked: Redirected to non-HTTP(S) scheme.",
                    "finalUrl": current_url,
                    "title": None,
                    "canonicalUrl": None,
                    "accessStatus": "UNAVAILABLE",
                    "detailedStatus": "SSRF_BLOCKED",
                    "isSsrfBlocked": True,
                }
            if parsed_current.username or parsed_current.password:
                return {
                    "success": False,
                    "textOrError": "SSRF Blocked: Redirected to URL with embedded credentials.",
                    "finalUrl": current_url,
                    "title": None,
                    "canonicalUrl": None,
                    "accessStatus": "UNAVAILABLE",
                    "detailedStatus": "SSRF_BLOCKED",
                    "isSsrfBlocked": True,
                }
            hostname = parsed_current.hostname
            try:
                port = parsed_current.port or (443 if scheme == "https" else 80)
            except ValueError:
                port = 443 if scheme == "https" else 80
            if port < 1 or port > 65535:
                return {
                    "success": False,
                    "textOrError": f"Invalid port {port} in URL.",
                    "finalUrl": current_url,
                    "title": None,
                    "canonicalUrl": None,
                    "accessStatus": "UNAVAILABLE",
                    "detailedStatus": "SOURCE_UNAVAILABLE",
                    "isSsrfBlocked": False,
                }

            ok_dns, dns_code, dns_msg, validated_ips = resolve_and_validate_host(hostname or "", port)
            if not ok_dns or not is_host_allowed(hostname or ""):
                is_ssrf = (dns_code == "SSRF_BLOCKED") or ok_dns
                return {
                    "success": False,
                    "textOrError": dns_msg or f"SSRF Blocked: Access to private or restricted network address '{hostname}' is not permitted.",
                    "finalUrl": current_url,
                    "title": None,
                    "canonicalUrl": None,
                    "accessStatus": "UNAVAILABLE",
                    "detailedStatus": "SSRF_BLOCKED" if is_ssrf else dns_code,
                    "isSsrfBlocked": is_ssrf,
                }

            # Build DNS-pinned target URL so httpx cannot re-resolve to a different IP (DNS rebinding guard)
            req_url = current_url
            req_headers = dict(base_headers)
            req_ext: Dict[str, Any] = {}
            if validated_ips:
                pinned_ip = validated_ips[0]
                pinned_host = f"[{pinned_ip}]" if ":" in pinned_ip else pinned_ip
                port_part = f":{parsed_current.port}" if parsed_current.port else ""
                path_part = parsed_current.path or "/"
                if parsed_current.query:
                    path_part += f"?{parsed_current.query}"
                req_url = f"{scheme}://{pinned_host}{port_part}{path_part}"
                req_headers["Host"] = parsed_current.netloc
                if scheme == "https":
                    req_ext["sni_hostname"] = hostname

            try:
                response = None
                client = get_shared_http_client()
                max_attempts = 3
                for attempt in range(max_attempts):
                    try:
                        if req_ext:
                            response = await client.get(req_url, headers=req_headers, extensions=req_ext)
                        else:
                            response = await client.get(req_url, headers=req_headers)
                        status_code = response.status_code if isinstance(response.status_code, int) else 0
                        if status_code == 429 and attempt < max_attempts - 1:
                            wait_s = _parse_retry_after(response.headers.get("Retry-After"), default=0.5 * (attempt + 1), max_wait=3.0)
                            await asyncio.sleep(wait_s)
                            continue
                        if 500 <= status_code <= 599 and attempt < max_attempts - 1:
                            await asyncio.sleep(0.3 * (attempt + 1))
                            continue
                        break
                    except httpx.TimeoutException:
                        if attempt < max_attempts - 1:
                            await asyncio.sleep(0.3 * (attempt + 1))
                            continue
                        raise

                if response is None:
                    return {
                        "success": False,
                        "textOrError": "No HTTP response received from citation source.",
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "UNAVAILABLE",
                        "detailedStatus": "SOURCE_UNAVAILABLE",
                        "isSsrfBlocked": False,
                    }

                if response.status_code in (301, 302, 303, 307, 308) or response.is_redirect:
                    redirect_location = response.headers.get("Location")
                    if not redirect_location:
                        return {
                            "success": False,
                            "textOrError": "Redirect location header missing.",
                            "finalUrl": current_url,
                            "title": None,
                            "canonicalUrl": None,
                            "accessStatus": "UNAVAILABLE",
                            "detailedStatus": "SOURCE_UNAVAILABLE",
                            "isSsrfBlocked": False,
                        }
                    current_url = urljoin(current_url, redirect_location)
                    continue

                if response.status_code == 304:
                    return {
                        "success": False,
                        "textOrError": "HTTP 304 Not Modified returned with no cached body available.",
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "UNAVAILABLE",
                        "detailedStatus": "SOURCE_UNAVAILABLE",
                        "isSsrfBlocked": False,
                    }

                if response.status_code == 204:
                    return {
                        "success": False,
                        "textOrError": "Source returned an empty response (HTTP 204 No Content).",
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "UNAVAILABLE",
                        "detailedStatus": "CONTENT_EXTRACTION_FAILED",
                        "isSsrfBlocked": False,
                    }

                if response.status_code == 400:
                    return {
                        "success": False,
                        "textOrError": "Bad request (HTTP 400): the source URL or query was rejected by the remote server.",
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "UNAVAILABLE",
                        "detailedStatus": "SOURCE_UNAVAILABLE",
                        "isSsrfBlocked": False,
                    }

                if response.status_code == 401:
                    return {
                        "success": False,
                        "textOrError": "Authentication required (HTTP 401): source requires login.",
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "AUTHENTICATION_REQUIRED",
                        "detailedStatus": "AUTHENTICATION_REQUIRED",
                        "isSsrfBlocked": False,
                    }

                if response.status_code == 403:
                    body_low = (getattr(response, "text", "") or "").lower()
                    if any(bm in body_low for bm in BOT_CHALLENGE_MARKERS):
                        return {
                            "success": False,
                            "textOrError": "Bot verification or CAPTCHA challenge blocked automated access (HTTP 403).",
                            "finalUrl": current_url,
                            "title": None,
                            "canonicalUrl": None,
                            "accessStatus": "BOT_CHALLENGE",
                            "detailedStatus": "BOT_CHALLENGE",
                            "isSsrfBlocked": False,
                        }
                    return {
                        "success": False,
                        "textOrError": "Access restricted (HTTP 403): source requires authentication or blocks automated access.",
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "PAYWALLED",
                        "detailedStatus": "ACCESS_DENIED",
                        "isSsrfBlocked": False,
                    }

                if response.status_code in (404, 410):
                    msg = (
                        "Source permanently removed (HTTP 410 Gone)."
                        if response.status_code == 410
                        else "Source not found (HTTP 404): the cited URL does not exist or has been removed."
                    )
                    return {
                        "success": False,
                        "textOrError": msg,
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "UNAVAILABLE",
                        "detailedStatus": "RESOURCE_NOT_FOUND",
                        "isSsrfBlocked": False,
                    }

                if response.status_code == 429:
                    return {
                        "success": False,
                        "textOrError": "Rate limited by citation source (HTTP 429 Too Many Requests).",
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "UNAVAILABLE",
                        "detailedStatus": "RATE_LIMITED",
                        "isSsrfBlocked": False,
                    }

                if 500 <= response.status_code <= 599:
                    return {
                        "success": False,
                        "textOrError": f"Upstream server error (HTTP {response.status_code}) while fetching citation source.",
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "UNAVAILABLE",
                        "detailedStatus": "SOURCE_UNAVAILABLE",
                        "isSsrfBlocked": False,
                    }

                if response.status_code == 202:
                    body_bytes = response.content or b""
                    body_str = body_bytes.decode("utf-8", errors="replace").strip()
                    body_low = body_str.lower()
                    if any(bm in body_low for bm in BOT_CHALLENGE_MARKERS):
                        return {
                            "success": False,
                            "textOrError": "Bot verification or CAPTCHA challenge blocked automated access (HTTP 202).",
                            "finalUrl": current_url,
                            "title": None,
                            "canonicalUrl": None,
                            "accessStatus": "BOT_CHALLENGE",
                            "detailedStatus": "BOT_CHALLENGE",
                            "isSsrfBlocked": False,
                        }
                    # Check for documented polling URL in Location / Content-Location / JSON body
                    poll_url = response.headers.get("Location") or response.headers.get("Content-Location")
                    if not poll_url and body_str.startswith("{"):
                        try:
                            j_202 = json.loads(body_str)
                            if isinstance(j_202, dict):
                                poll_url = j_202.get("status_url") or j_202.get("poll_url") or j_202.get("result_url") or j_202.get("location")
                        except Exception:
                            pass
                    if poll_url and isinstance(poll_url, str):
                        resolved_poll = urljoin(current_url, poll_url.strip())
                        if resolved_poll != current_url:
                            await asyncio.sleep(_parse_retry_after(response.headers.get("Retry-After"), default=0.5, max_wait=2.0))
                            current_url = resolved_poll
                            continue
                    # If body is empty or looks like an async pending stub rather than actual source content
                    is_async_stub = (
                        not body_str
                        or len(body_str) < 40
                        or (
                            len(body_str) < 500
                            and any(k in body_low for k in ('"status"', "processing", "queued", "accepted", "pending", "in_progress"))
                        )
                    )
                    if is_async_stub:
                        return {
                            "success": False,
                            "textOrError": "Source accepted the request for asynchronous processing (HTTP 202) and has not yet produced verifiable content.",
                            "finalUrl": current_url,
                            "title": None,
                            "canonicalUrl": None,
                            "accessStatus": "PENDING",
                            "detailedStatus": "SOURCE_PENDING",
                            "isSsrfBlocked": False,
                        }
                    # Otherwise fall through to Content-Type / body validation below

                elif response.status_code not in (200, 206):
                    return {
                        "success": False,
                        "textOrError": f"HTTP Error {response.status_code} while fetching citation source.",
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "UNAVAILABLE",
                        "detailedStatus": "SOURCE_UNAVAILABLE",
                        "isSsrfBlocked": False,
                    }

                content_type = response.headers.get("Content-Type", "").lower()
                if len(response.content) > max_bytes:
                    return {
                        "success": False,
                        "textOrError": f"Response exceeds maximum allowed size ({max_bytes // (1024 * 1024)}MB).",
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "UNAVAILABLE",
                        "detailedStatus": "SOURCE_UNAVAILABLE",
                        "isSsrfBlocked": False,
                    }

                raw_bytes = response.content or b""
                if not raw_bytes.strip():
                    return {
                        "success": False,
                        "textOrError": f"Source returned an empty response body (HTTP {response.status_code}).",
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "UNAVAILABLE",
                        "detailedStatus": "CONTENT_EXTRACTION_FAILED",
                        "isSsrfBlocked": False,
                    }

                if "pdf" in content_type or raw_bytes.startswith(b"%PDF-"):
                    pdf_text, is_encrypted, pdf_err = _extract_pdf_text_with_fallback(raw_bytes)
                    if is_encrypted:
                        return {
                            "success": False,
                            "textOrError": pdf_err or "PDF source is encrypted and cannot be read.",
                            "finalUrl": current_url,
                            "title": None,
                            "canonicalUrl": None,
                            "accessStatus": "PAYWALLED",
                            "detailedStatus": "ACCESS_DENIED",
                            "isSsrfBlocked": False,
                        }
                    if pdf_text:
                        return {
                            "success": True,
                            "textOrError": pdf_text[:25000],
                            "finalUrl": current_url,
                            "title": parsed_current.netloc,
                            "canonicalUrl": current_url,
                            "accessStatus": "OPEN",
                            "detailedStatus": "SOURCE_OPEN",
                            "isSsrfBlocked": False,
                        }
                    return {
                        "success": False,
                        "textOrError": pdf_err or "PDF yielded no selectable text.",
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "UNAVAILABLE",
                        "detailedStatus": "PDF_EXTRACTION_FAILED",
                        "isSsrfBlocked": False,
                    }

                if "html" in content_type or b"<html" in raw_bytes[:2048].lower() or b"<!doctype" in raw_bytes[:2048].lower():
                    html_str = raw_bytes.decode("utf-8", errors="replace")
                    title_m = HTML_TITLE_RE.search(html_str)
                    page_title = html_lib.unescape(re.sub(r"\s+", " ", title_m.group(1)).strip()) if title_m else None
                    can_m = CANONICAL_RE.search(html_str)
                    canonical_url = can_m.group(1).strip() if can_m else None

                    lower_html = html_str.lower()
                    if any(bm in lower_html for bm in BOT_CHALLENGE_MARKERS):
                        return {
                            "success": False,
                            "textOrError": "Bot verification or CAPTCHA challenge detected; source content could not be retrieved.",
                            "finalUrl": current_url,
                            "title": page_title,
                            "canonicalUrl": canonical_url,
                            "accessStatus": "BOT_CHALLENGE",
                            "detailedStatus": "BOT_CHALLENGE",
                            "isSsrfBlocked": False,
                        }

                    text = extract_clean_text_from_html(html_str)
                    lower_txt = text.lower()
                    if any(bm in lower_txt for bm in BOT_CHALLENGE_MARKERS):
                        return {
                            "success": False,
                            "textOrError": "Bot verification or CAPTCHA challenge detected; source content could not be retrieved.",
                            "finalUrl": current_url,
                            "title": page_title,
                            "canonicalUrl": canonical_url,
                            "accessStatus": "BOT_CHALLENGE",
                            "detailedStatus": "BOT_CHALLENGE",
                            "isSsrfBlocked": False,
                        }
                    if any(am in lower_txt for am in AUTH_REQUIRED_MARKERS) and len(text) < 600:
                        return {
                            "success": False,
                            "textOrError": "Authentication required to read this source.",
                            "finalUrl": current_url,
                            "title": page_title,
                            "canonicalUrl": canonical_url,
                            "accessStatus": "AUTHENTICATION_REQUIRED",
                            "detailedStatus": "AUTHENTICATION_REQUIRED",
                            "isSsrfBlocked": False,
                        }
                    if any(pm in lower_txt for pm in PAYWALL_MARKERS) and len(text) < 800:
                        return {
                            "success": False,
                            "textOrError": "Source appears paywalled or requires sign-in to read full content.",
                            "finalUrl": current_url,
                            "title": page_title,
                            "canonicalUrl": canonical_url,
                            "accessStatus": "PAYWALLED",
                            "detailedStatus": "PAYWALLED",
                            "isSsrfBlocked": False,
                        }
                    if len(text) < 120 and ("javascript" in lower_html or "<noscript" in lower_html):
                        return {
                            "success": False,
                            "textOrError": "Page requires JavaScript rendering to display content.",
                            "finalUrl": current_url,
                            "title": page_title,
                            "canonicalUrl": canonical_url,
                            "accessStatus": "JS_REQUIRED",
                            "detailedStatus": "SOURCE_UNAVAILABLE",
                            "isSsrfBlocked": False,
                        }
                    if len(text) < 20:
                        return {
                            "success": False,
                            "textOrError": "Could not extract readable main content from HTML page.",
                            "finalUrl": current_url,
                            "title": page_title,
                            "canonicalUrl": canonical_url,
                            "accessStatus": "UNAVAILABLE",
                            "detailedStatus": "CONTENT_EXTRACTION_FAILED",
                            "isSsrfBlocked": False,
                        }

                    return {
                        "success": True,
                        "textOrError": text[:25000],
                        "finalUrl": current_url,
                        "title": page_title or parsed_current.netloc,
                        "canonicalUrl": canonical_url,
                        "accessStatus": "OPEN",
                        "detailedStatus": "SOURCE_OPEN",
                        "isSsrfBlocked": False,
                    }

                if "text/" in content_type or "json" in content_type or "xml" in content_type:
                    text = raw_bytes.decode("utf-8", errors="replace").strip()
                    if "json" in content_type:
                        try:
                            parsed_json = json.loads(text)
                            if not parsed_json:
                                text = ""
                        except Exception:
                            pass
                    if len(text) < 20:
                        return {
                            "success": False,
                            "textOrError": "Source response contained insufficient readable content.",
                            "finalUrl": current_url,
                            "title": parsed_current.netloc,
                            "canonicalUrl": current_url,
                            "accessStatus": "UNAVAILABLE",
                            "detailedStatus": "CONTENT_EXTRACTION_FAILED",
                            "isSsrfBlocked": False,
                        }
                    return {
                        "success": True,
                        "textOrError": text[:25000],
                        "finalUrl": current_url,
                        "title": parsed_current.netloc,
                        "canonicalUrl": current_url,
                        "accessStatus": "OPEN",
                        "detailedStatus": "SOURCE_OPEN",
                        "isSsrfBlocked": False,
                    }

                return {
                    "success": False,
                    "textOrError": f"Unsupported Content-Type '{content_type}' for citation text verification.",
                    "finalUrl": current_url,
                    "title": None,
                    "canonicalUrl": None,
                    "accessStatus": "UNAVAILABLE",
                    "detailedStatus": "CONTENT_EXTRACTION_FAILED",
                    "isSsrfBlocked": False,
                }

            except httpx.TimeoutException:
                return {
                    "success": False,
                    "textOrError": "Timeout: Citation source took too long to respond.",
                    "finalUrl": current_url,
                    "title": None,
                    "canonicalUrl": None,
                    "accessStatus": "UNAVAILABLE",
                    "detailedStatus": "TIMEOUT",
                    "isSsrfBlocked": False,
                }
            except Exception as e:
                err_low = str(e).lower()
                if "certificate" in err_low or "ssl" in err_low:
                    logger.warning(f"TLS/SSL error fetching citation URL {current_url}: {e}")
                    return {
                        "success": False,
                        "textOrError": f"TLS/SSL certificate verification failed for citation source: {str(e)}",
                        "finalUrl": current_url,
                        "title": None,
                        "canonicalUrl": None,
                        "accessStatus": "UNAVAILABLE",
                        "detailedStatus": "SOURCE_UNAVAILABLE",
                        "isSsrfBlocked": False,
                    }
                logger.warning(f"Error fetching citation URL {current_url}: {e}")
                return {
                    "success": False,
                    "textOrError": f"Connection failed: {str(e)}",
                    "finalUrl": current_url,
                    "title": None,
                    "canonicalUrl": None,
                    "accessStatus": "UNAVAILABLE",
                    "detailedStatus": "SOURCE_UNAVAILABLE",
                    "isSsrfBlocked": False,
                }

        return {
            "success": False,
            "textOrError": "Too many redirects encountered while resolving citation.",
            "finalUrl": current_url,
            "title": None,
            "canonicalUrl": None,
            "accessStatus": "UNAVAILABLE",
            "detailedStatus": "SOURCE_UNAVAILABLE",
            "isSsrfBlocked": False,
        }

    async def resolve_doi_via_crossref(self, doi: str) -> Tuple[bool, str, Optional[str], Optional[str]]:
        """Backward-compatible wrapper returning (success, text_or_err, title, resolved_url)."""
        meta = await self.resolve_doi_metadata(doi)
        return meta["success"], meta["textOrError"], meta["title"], meta["resolvedUrl"]

    async def resolve_doi_metadata(self, doi: str) -> Dict[str, Any]:
        """
        Resolves a DOI via Crossref, OpenAlex, PubMed, and (as fallback) landing URL.
        Verifies DOI equality to detect metadata mismatches.
        """
        clean_doi = doi.strip()
        match = DOI_PATTERN.search(clean_doi)
        if match:
            clean_doi = match.group(1)

        if not re.match(r"^10\.\d{4,9}/[-._;()/:A-Za-z0-9]+$", clean_doi):
            return {
                "success": False,
                "textOrError": f"Malformed DOI format: '{doi}'.",
                "title": None,
                "resolvedUrl": None,
                "resolvedDoi": None,
                "authors": [],
                "publishedDate": None,
                "journal": None,
                "metadataMismatch": False,
                "accessStatus": "UNAVAILABLE",
            }

        headers = {"User-Agent": "VERITAS-CitationVerifier/1.0 (mailto:support@veritas.app)"}
        title: Optional[str] = None
        authors: List[str] = []
        published_date: Optional[str] = None
        journal: Optional[str] = None
        resolved_url: Optional[str] = None
        resolved_doi: Optional[str] = None
        abstract_text: str = ""
        metadata_mismatch = False

        try:
            async with httpx.AsyncClient(timeout=8.0) as client:
                # 1. Crossref
                res = await client.get(f"https://api.crossref.org/works/{clean_doi}", headers=headers)
                if res.status_code == 200:
                    data = res.json().get("message", {})
                    resolved_doi = (data.get("DOI") or clean_doi).strip()
                    if resolved_doi.lower() != clean_doi.lower():
                        metadata_mismatch = True
                    title_list = data.get("title", [])
                    title = title_list[0] if title_list else None
                    journal_list = data.get("container-title", [])
                    journal = journal_list[0] if journal_list else None
                    for a in (data.get("author") or [])[:8]:
                        name = " ".join(p for p in [a.get("given", ""), a.get("family", "")] if p).strip()
                        if name:
                            authors.append(name)
                    date_parts = ((data.get("published") or data.get("published-print") or data.get("created") or {}).get("date-parts") or [[]])[0]
                    if date_parts:
                        published_date = "-".join(str(x) for x in date_parts)
                    raw_abs = data.get("abstract", "")
                    if raw_abs:
                        abstract_text = extract_clean_text_from_html(raw_abs)
                    resolved_url = data.get("URL") or f"https://doi.org/{clean_doi}"

                # 2. OpenAlex fallback / enrichment
                if not abstract_text or not title:
                    try:
                        oa_res = await client.get(
                            f"https://api.openalex.org/works/https://doi.org/{clean_doi}",
                            headers=headers,
                        )
                        if oa_res.status_code == 200:
                            oa = oa_res.json()
                            oa_doi = (oa.get("doi") or "").replace("https://doi.org/", "").strip()
                            if oa_doi and oa_doi.lower() != clean_doi.lower():
                                metadata_mismatch = True
                            resolved_doi = resolved_doi or oa_doi or clean_doi
                            title = title or oa.get("title")
                            published_date = published_date or oa.get("publication_date")
                            if not journal:
                                journal = ((oa.get("primary_location") or {}).get("source") or {}).get("display_name")
                            if not authors:
                                for auth in (oa.get("authorships") or [])[:8]:
                                    dn = (auth.get("author") or {}).get("display_name")
                                    if dn:
                                        authors.append(dn)
                            resolved_url = resolved_url or f"https://doi.org/{clean_doi}"
                            inv = oa.get("abstract_inverted_index") or {}
                            if isinstance(inv, dict) and inv and not abstract_text:
                                words_by_pos: Dict[int, str] = {}
                                for word, positions in inv.items():
                                    for pos in positions:
                                        words_by_pos[int(pos)] = word
                                abstract_text = " ".join(
                                    words_by_pos[idx] for idx in sorted(words_by_pos.keys())
                                ).strip()
                    except Exception:
                        pass

                # 3. PubMed fallback when abstract is still absent
                if not abstract_text:
                    try:
                        es = await client.get(
                            "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esearch.fcgi",
                            params={"db": "pubmed", "term": f"{clean_doi}[DOI]", "retmode": "json"},
                        )
                        if es.status_code == 200:
                            ids = (es.json().get("esearchresult") or {}).get("idlist") or []
                            if ids:
                                ef = await client.get(
                                    "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi",
                                    params={"db": "pubmed", "id": ids[0], "retmode": "xml"},
                                )
                                if ef.status_code == 200:
                                    root = ET.fromstring(ef.text)
                                    abs_parts = [
                                        "".join(el.itertext()).strip()
                                        for el in root.findall(".//AbstractText")
                                    ]
                                    if abs_parts:
                                        abstract_text = " ".join(abs_parts).strip()
                    except Exception:
                        pass

                if not title and not abstract_text:
                    return {
                        "success": False,
                        "textOrError": f"DOI '{clean_doi}' was not found in Crossref, OpenAlex, or PubMed.",
                        "title": None,
                        "resolvedUrl": None,
                        "resolvedDoi": None,
                        "authors": [],
                        "publishedDate": None,
                        "journal": None,
                        "metadataMismatch": False,
                        "accessStatus": "UNAVAILABLE",
                        "detailedStatus": "DOI_NOT_FOUND",
                    }

                if abstract_text:
                    return {
                        "success": True,
                        "textOrError": abstract_text,
                        "title": title or "Scholarly Publication",
                        "resolvedUrl": resolved_url or f"https://doi.org/{clean_doi}",
                        "resolvedDoi": resolved_doi or clean_doi,
                        "authors": authors,
                        "publishedDate": published_date,
                        "journal": journal,
                        "metadataMismatch": metadata_mismatch,
                        "accessStatus": "OPEN",
                    }

                # 4. Landing page fallback if abstract is absent
                if resolved_url:
                    url_res = await self.fetch_url_detailed(resolved_url)
                    if url_res["success"]:
                        return {
                            "success": True,
                            "textOrError": url_res["textOrError"],
                            "title": title or url_res["title"] or "Scholarly Publication",
                            "resolvedUrl": url_res["finalUrl"] or resolved_url,
                            "resolvedDoi": resolved_doi or clean_doi,
                            "authors": authors,
                            "publishedDate": published_date,
                            "journal": journal,
                            "metadataMismatch": metadata_mismatch,
                            "accessStatus": url_res["accessStatus"],
                        }
                    return {
                        "success": True,
                        "textOrError": f"Title: {title}. DOI: {clean_doi}. (Abstract unavailable; full text could not be fetched: {url_res['textOrError']})",
                        "title": title or "Scholarly Publication",
                        "resolvedUrl": resolved_url,
                        "resolvedDoi": resolved_doi or clean_doi,
                        "authors": authors,
                        "publishedDate": published_date,
                        "journal": journal,
                        "metadataMismatch": metadata_mismatch,
                        "accessStatus": "METADATA_ONLY",
                        "detailedStatus": "METADATA_ONLY",
                    }

                return {
                    "success": True,
                    "textOrError": f"Title: {title}. DOI: {clean_doi}.",
                    "title": title,
                    "resolvedUrl": f"https://doi.org/{clean_doi}",
                    "resolvedDoi": resolved_doi or clean_doi,
                    "authors": authors,
                    "publishedDate": published_date,
                    "journal": journal,
                    "metadataMismatch": metadata_mismatch,
                    "accessStatus": "METADATA_ONLY",
                    "detailedStatus": "METADATA_ONLY",
                }
        except Exception as e:
            logger.warning(f"DOI resolution failed for {doi}: {e}")
            return {
                "success": False,
                "textOrError": f"DOI resolution error: {e}",
                "title": None,
                "resolvedUrl": None,
                "resolvedDoi": None,
                "authors": [],
                "publishedDate": None,
                "journal": None,
                "metadataMismatch": False,
                "accessStatus": "UNAVAILABLE",
            }

    async def verify_citation(
        self,
        claim: str,
        citation: Optional[str] = None,
        doi: Optional[str] = None,
        url: Optional[str] = None,
        context: Optional[str] = None,
    ) -> CitationVerifyResponse:
        """
        Core verification pipeline for a claim against a DOI, URL, DOI+URL, or passage.
        """
        claim_clean = claim.strip()
        doi_input = (doi or "").strip()
        url_input = (url or "").strip()
        cit_input = (citation or "").strip()

        # Backward-compatible routing when only `citation` is provided
        if not doi_input and not url_input and cit_input:
            if "|" in cit_input:
                for part in [p.strip() for p in cit_input.split("|") if p.strip()]:
                    if not doi_input and (DOI_PATTERN.search(part) or part.lower().startswith("10.")):
                        doi_input = part
                    elif not url_input and part.lower().startswith(("http://", "https://", "ftp://", "file://")):
                        url_input = part
            elif DOI_PATTERN.search(cit_input) or cit_input.lower().startswith("10."):
                doi_input = cit_input
            elif cit_input.lower().startswith(("http://", "https://", "ftp://", "file://")):
                url_input = cit_input
            elif RFC_PATTERN.search(cit_input):
                rfc_num = RFC_PATTERN.search(cit_input).group(1)
                url_input = f"https://www.rfc-editor.org/rfc/rfc{rfc_num}"
            elif ARXIV_PATTERN.search(cit_input):
                arxiv_id = ARXIV_PATTERN.search(cit_input).group(1)
                url_input = f"https://arxiv.org/abs/{arxiv_id}"
            elif PMID_PATTERN.search(cit_input):
                pmid = PMID_PATTERN.search(cit_input).group(1)
                url_input = f"https://pubmed.ncbi.nlm.nih.gov/{pmid}/"

        display_citation = cit_input or " + ".join(x for x in [doi_input, url_input] if x)

        source_title: Optional[str] = None
        resolved_url: Optional[str] = None
        canonical_url: Optional[str] = None
        resolved_doi: Optional[str] = None
        authors: List[str] = []
        published_date: Optional[str] = None
        journal: Optional[str] = None
        access_status = "OPEN"
        metadata_mismatch = False
        limitations: Optional[str] = None
        source_texts: List[str] = []

        metadata_only = False

        # 1A. Resolve DOI if provided
        if doi_input:
            doi_meta = await self.resolve_doi_metadata(doi_input)
            if not doi_meta["success"]:
                if not url_input:
                    return CitationVerifyResponse(
                        verdict=CitationVerdictEnum.SOURCE_UNAVAILABLE,
                        confidenceScore=0.0,
                        claim=claim_clean,
                        citation=display_citation,
                        resolvedSourceUrl=None,
                        sourceTitle=None,
                        accessStatus=doi_meta["accessStatus"],
                        detailedStatus=doi_meta.get("detailedStatus", "DOI_NOT_FOUND"),
                        explanation=f"The cited DOI could not be resolved: {doi_meta['textOrError']}",
                        stance="neutral",
                        quoteValid=False,
                    )
                limitations = f"DOI resolution failed ({doi_meta['textOrError']}); evaluated supplied URL instead."
            else:
                source_title = doi_meta["title"]
                resolved_url = doi_meta["resolvedUrl"]
                resolved_doi = doi_meta["resolvedDoi"]
                authors = doi_meta["authors"]
                published_date = doi_meta["publishedDate"]
                journal = doi_meta["journal"]
                metadata_mismatch = doi_meta["metadataMismatch"]
                access_status = doi_meta["accessStatus"]
                metadata_only = doi_meta.get("detailedStatus") == "METADATA_ONLY"
                source_texts.append(doi_meta["textOrError"])

        # 1B. Fetch URL if provided
        if url_input:
            url_res = await self.fetch_url_detailed(url_input)
            if not url_res["success"]:
                if url_res["isSsrfBlocked"] or not source_texts:
                    return CitationVerifyResponse(
                        verdict=CitationVerdictEnum.SOURCE_UNAVAILABLE,
                        confidenceScore=0.0,
                        claim=claim_clean,
                        citation=display_citation,
                        resolvedSourceUrl=url_res["finalUrl"] or url_input,
                        sourceTitle=source_title or url_res["title"],
                        sourceAuthors=authors,
                        publishedDate=published_date,
                        journal=journal,
                        resolvedDoi=resolved_doi,
                        canonicalUrl=url_res["canonicalUrl"],
                        domain=urlparse(url_res["finalUrl"] or url_input).netloc or None,
                        accessStatus=url_res["accessStatus"],
                        detailedStatus=url_res.get("detailedStatus", "SOURCE_UNAVAILABLE"),
                        metadataMismatch=metadata_mismatch,
                        explanation=f"Source unavailable: {url_res['textOrError']}",
                        stance="neutral",
                        isSsrfBlocked=url_res["isSsrfBlocked"],
                        quoteValid=False,
                    )
                limitations = (limitations + " " if limitations else "") + f"URL fetch failed: {url_res['textOrError']}"
            else:
                metadata_only = False
                final_u = url_res["finalUrl"] or url_input
                if doi_input and resolved_url and urlparse(final_u).netloc != urlparse(resolved_url).netloc:
                    # Note when user URL domain differs from DOI canonical host (not automatically wrong, e.g. preprint/mirror)
                    if url_res["title"] and source_title and source_title.lower()[:20] not in url_res["title"].lower():
                        metadata_mismatch = True
                resolved_url = final_u
                canonical_url = url_res["canonicalUrl"] or final_u
                source_title = source_title or url_res["title"] or urlparse(final_u).netloc
                access_status = url_res["accessStatus"]
                source_texts.append(url_res["textOrError"])

        # 1C. Raw text citation fallback
        if not doi_input and not url_input and cit_input:
            source_texts.append(cit_input)
            source_title = "Provided Citation Text"

        combined_source_text = "\n\n".join(t for t in source_texts if t).strip()
        if not combined_source_text or len(combined_source_text) < 10:
            return CitationVerifyResponse(
                verdict=CitationVerdictEnum.SOURCE_UNAVAILABLE,
                confidenceScore=0.0,
                claim=claim_clean,
                citation=display_citation,
                resolvedSourceUrl=resolved_url,
                sourceTitle=source_title,
                sourceAuthors=authors,
                publishedDate=published_date,
                journal=journal,
                resolvedDoi=resolved_doi,
                canonicalUrl=canonical_url,
                domain=urlparse(resolved_url).netloc if resolved_url else None,
                accessStatus=access_status,
                metadataMismatch=metadata_mismatch,
                explanation="The cited source did not contain sufficient textual content to evaluate.",
                stance="neutral",
                quoteValid=False,
            )

        # 2. Select most claim-relevant passages and run comparator
        llm_passage, top_passages = _select_relevant_passages(claim_clean, combined_source_text)
        extracted_claim = ExtractedClaim(
            id="CLM-CIT-001",
            original_claim=claim_clean,
            rewritten_claim=claim_clean,
            start_offset=0,
            end_offset=len(claim_clean),
            resolution_notes=context,
        )
        passage = Passage(
            source_name=source_title or "Cited Source",
            title=source_title or "Citation Document",
            url=resolved_url or "",
            text_passage=llm_passage,
            provider="citation",
        )
        comp_result = await self.comparator.compare(extracted_claim, passage)

        # 3. Strict verbatim quote verification against retrieved source text
        quote = comp_result.verbatim_quote.strip() if comp_result.verbatim_quote else ""
        norm_quote = _normalize_ws(quote).strip(".,;:!?\"'()[]{}- ")
        quote_valid = bool(
            comp_result.quote_valid
            and len(norm_quote) >= 12
            and norm_quote in _normalize_ws(combined_source_text)
        )
        if not quote_valid:
            quote = ""

        # If DOI resolved only bibliographic metadata (no abstract or full text), never pretend full-text verification succeeded
        if metadata_only:
            return CitationVerifyResponse(
                verdict=CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT,
                confidenceScore=0.0,
                claim=claim_clean,
                citation=display_citation,
                resolvedSourceUrl=resolved_url,
                sourceTitle=source_title,
                sourceAuthors=authors,
                publishedDate=published_date,
                journal=journal,
                resolvedDoi=resolved_doi,
                canonicalUrl=canonical_url,
                domain=urlparse(resolved_url).netloc if resolved_url else None,
                accessStatus="METADATA_ONLY",
                detailedStatus="METADATA_ONLY",
                metadataMismatch=metadata_mismatch,
                retrievedPassages=[],
                extractedQuote=None,
                quoteValid=False,
                explanation="Only bibliographic metadata (title/authors/DOI) was available; full text or abstract could not be retrieved to verify the claim.",
                stance="neutral",
                sourceType="Peer-Reviewed / DOI",
                isSsrfBlocked=False,
                limitations="Full text and abstract unavailable; metadata-only resolution.",
            )

        stance = comp_result.stance
        if stance == StanceEnum.SUPPORTS:
            if quote_valid and len(quote) >= 15:
                verdict = CitationVerdictEnum.CITATION_SUPPORTS
                detailed_status = "CITATION_SUPPORTS"
                confidence = 0.95
                explanation = f'The citation directly supports the claim with validated evidence: "{quote}"'
            else:
                verdict = CitationVerdictEnum.CITATION_PARTIALLY_SUPPORTS
                detailed_status = "INSUFFICIENT_EVIDENCE"
                confidence = 0.75
                explanation = "The citation partially corroborates the claim, but a verbatim supporting quotation could not be validated."
        elif stance == StanceEnum.CONTRADICTS:
            verdict = CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT
            detailed_status = "CITATION_CONTRADICTS"
            confidence = 0.90
            explanation = f"The cited source contradicts or refutes the claim: {comp_result.explanation or 'Evidence disagrees with the statement.'}"
        else:
            verdict = CitationVerdictEnum.CITATION_DOES_NOT_SUPPORT
            detailed_status = "CITATION_DOES_NOT_SUPPORT"
            confidence = 0.85
            explanation = "The cited source does not provide supporting evidence for this specific claim."

        if metadata_mismatch:
            limitations = (limitations + " " if limitations else "") + "Metadata mismatch detected between requested DOI/URL and resolved publication."

        source_type = (
            "Peer-Reviewed / DOI + URL"
            if (doi_input and url_input)
            else ("Peer-Reviewed / DOI" if doi_input else ("Web URL" if url_input else "Text Citation"))
        )

        return CitationVerifyResponse(
            verdict=verdict,
            confidenceScore=confidence,
            claim=claim_clean,
            citation=display_citation,
            resolvedSourceUrl=resolved_url,
            sourceTitle=source_title,
            sourceAuthors=authors,
            publishedDate=published_date,
            journal=journal,
            resolvedDoi=resolved_doi,
            canonicalUrl=canonical_url,
            domain=urlparse(resolved_url).netloc if resolved_url else None,
            accessStatus=access_status,
            detailedStatus=detailed_status,
            metadataMismatch=metadata_mismatch,
            retrievedPassages=top_passages,
            extractedQuote=quote if quote else None,
            quoteValid=quote_valid,
            explanation=explanation,
            stance=stance.value,
            sourceType=source_type,
            isSsrfBlocked=False,
            limitations=limitations,
        )
