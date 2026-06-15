"""TMDB canonicalisation client.

Decisions in research §R3: prefer year-pinned exact-title match; accept
Levenshtein distance ≤ 2 as a fuzzy fallback. Otherwise return None so the
spine stays in the unrecognised bucket (conservative on ownership claims).
"""

from __future__ import annotations

import asyncio
import itertools
import logging
import re

import httpx
from pydantic import BaseModel

from src.settings import get_settings

log = logging.getLogger(__name__)

_BASE_URL = "https://api.themoviedb.org"
_FUZZY_DISTANCE = 2
_TIMEOUT_SECONDS = 8.0


class TmdbError(Exception):
    """Raised when TMDB cannot be reached or returns an unusable response."""


class CanonicalFilm(BaseModel):
    tmdb_id: int
    canonical_title: str
    release_year: int


_PUNCT = re.compile(r"[^\w\s]+")
_WS = re.compile(r"\s+")


def _normalise(s: str) -> str:
    return _WS.sub(" ", _PUNCT.sub(" ", s.casefold())).strip()


def _levenshtein(a: str, b: str) -> int:
    if a == b:
        return 0
    if not a:
        return len(b)
    if not b:
        return len(a)
    prev = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        curr = [i]
        for j, cb in enumerate(b, 1):
            curr.append(
                min(
                    curr[j - 1] + 1,
                    prev[j] + 1,
                    prev[j - 1] + (0 if ca == cb else 1),
                )
            )
        prev = curr
    return prev[-1]


def _accepts(
    query: str,
    candidate_title: str,
    query_year: int | None,
    candidate_year: int | None,
) -> bool:
    q = _normalise(query)
    c = _normalise(candidate_title)
    if q == c:
        return True
    if query_year is not None and candidate_year is not None and query_year == candidate_year:
        return True
    return _levenshtein(q, c) <= _FUZZY_DISTANCE


def _release_year(raw: str | None) -> int | None:
    if not raw:
        return None
    try:
        return int(raw[:4])
    except ValueError:
        return None


class TmdbSearchHit(BaseModel):
    tmdb_id: int
    title: str
    release_year: int | None


def _generate_split_queries(query: str) -> list[str]:
    clean_query = query.strip()
    if not clean_query:
        return [clean_query]

    words = clean_query.split()
    longest_word = ""
    longest_idx = -1

    for idx, word in enumerate(words):
        # Strip punctuation to check word length
        clean_word = re.sub(r"[^\w]", "", word)
        if len(clean_word) >= 6 and clean_word.isalpha():
            if len(clean_word) > len(longest_word):
                longest_word = clean_word
                longest_idx = idx

    if longest_idx == -1:
        return [clean_query]

    results = [clean_query]
    orig_word = words[longest_idx]

    # Generate split options for the longest word (each part >= 3 chars)
    for i in range(3, len(orig_word) - 2):
        part1 = orig_word[:i]
        part2 = orig_word[i:]
        split_words = list(words)
        split_words[longest_idx] = f"{part1} {part2}"
        results.append(" ".join(split_words))

    return results


async def search_raw(query: str, limit: int = 10) -> list[TmdbSearchHit]:
    """Proxy for TMDB search (used by the wanted-add picker).

    Returns top `limit` hits, each as `(tmdb_id, title, release_year)`.
    Raises TmdbError on transport / non-2xx response failures.
    """
    settings = get_settings()
    queries = _generate_split_queries(query)
    log.info("tmdb.search_raw query=%r generated_queries=%r limit=%d", query, queries, limit)

    async def fetch_one(q: str) -> httpx.Response:
        async with httpx.AsyncClient(base_url=_BASE_URL, timeout=_TIMEOUT_SECONDS) as client:
            return await client.get(
                "/3/search/movie",
                params={
                    "api_key": settings.tmdb_api_key,
                    "query": q,
                    "include_adult": "false",
                    "language": "en-US",
                },
            )

    try:
        responses = await asyncio.gather(*(fetch_one(q) for q in queries))
    except httpx.HTTPError as exc:
        log.warning("tmdb.search_raw transport error queries=%r: %s", queries, exc)
        raise TmdbError(f"transport error: {exc}") from exc

    seen_ids = set()
    hits: list[TmdbSearchHit] = []

    for response in responses:
        if response.status_code != 200:
            log.warning(
                "tmdb.search_raw status=%s response=%r",
                response.status_code,
                response.text[:200]
            )
            continue

        payload = response.json()
        results = payload.get("results") or []
        for hit in results:
            tmdb_id = hit.get("id")
            title = hit.get("title") or hit.get("original_title") or ""
            if tmdb_id is None or not title:
                continue

            tid = int(tmdb_id)
            if tid not in seen_ids:
                seen_ids.add(tid)
                hits.append(
                    TmdbSearchHit(
                        tmdb_id=tid,
                        title=title,
                        release_year=_release_year(hit.get("release_date")),
                    )
                )

    return hits[:limit]


async def fetch_by_id(tmdb_id: int) -> CanonicalFilm | None:
    """Fetch canonical title/year for a known TMDB film ID via /movie/{id}."""
    settings = get_settings()
    log.info("tmdb.fetch_by_id tmdb_id=%d", tmdb_id)
    try:
        async with httpx.AsyncClient(base_url=_BASE_URL, timeout=_TIMEOUT_SECONDS) as client:
            response = await client.get(
                f"/3/movie/{tmdb_id}",
                params={"api_key": settings.tmdb_api_key, "language": "en-US"},
            )
    except httpx.HTTPError as exc:
        log.warning("tmdb.fetch_by_id transport error tmdb_id=%d: %s", tmdb_id, exc)
        raise TmdbError(f"transport error: {exc}") from exc

    if response.status_code == 404:
        return None
    if response.status_code != 200:
        log.warning(
            "tmdb.fetch_by_id non-200 tmdb_id=%d status=%s", tmdb_id, response.status_code
        )
        raise TmdbError(f"tmdb status {response.status_code}")

    payload = response.json()
    title = payload.get("title") or payload.get("original_title") or ""
    year = _release_year(payload.get("release_date"))
    if not title or year is None:
        return None
    return CanonicalFilm(tmdb_id=tmdb_id, canonical_title=title, release_year=year)


async def search_movie(query: str, year: int | None) -> CanonicalFilm | None:
    """Look up the canonical TMDB film for a recognised spine title.

    Returns None if no candidate clears the acceptance threshold.
    Raises TmdbError on transport / non-2xx response failures.
    """
    settings = get_settings()
    queries = _generate_split_queries(query)
    log.info("tmdb.search_movie query=%r generated_queries=%r year=%s", query, queries, year)

    async def fetch_one(q: str) -> httpx.Response:
        params: dict[str, str] = {
            "api_key": settings.tmdb_api_key,
            "query": q,
            "include_adult": "false",
            "language": "en-US",
        }
        if year is not None:
            params["primary_release_year"] = str(year)
            params["year"] = str(year)

        async with httpx.AsyncClient(base_url=_BASE_URL, timeout=_TIMEOUT_SECONDS) as client:
            return await client.get("/3/search/movie", params=params)

    try:
        responses = await asyncio.gather(*(fetch_one(q) for q in queries))
    except httpx.HTTPError as exc:
        log.warning("tmdb.search_movie transport error queries=%r: %s", queries, exc)
        raise TmdbError(f"transport error: {exc}") from exc

    for q, response in zip(queries, responses, strict=True):
        if response.status_code != 200:
            log.warning(
                "tmdb.search_movie non-200 query=%r status=%s body=%r",
                q,
                response.status_code,
                response.text[:200],
            )
            continue

        payload = response.json()
        results = payload.get("results") or []
        log.info("tmdb.search_movie query=%r returned=%d", q, len(results))

        for hit in results:
            title = hit.get("title") or hit.get("original_title") or ""
            candidate_year = _release_year(hit.get("release_date"))
            if _accepts(q, title, year, candidate_year):
                tmdb_id = hit.get("id")
                if tmdb_id is None or candidate_year is None or not title:
                    continue
                return CanonicalFilm(
                    tmdb_id=int(tmdb_id),
                    canonical_title=title,
                    release_year=candidate_year,
                )

    return None
