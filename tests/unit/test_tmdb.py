"""Tests for src.tmdb canonicalisation."""

from __future__ import annotations

from typing import Any

import httpx
import pytest

from src import tmdb


class _MockTransport(httpx.AsyncBaseTransport):
    def __init__(self, handler) -> None:
        self._handler = handler

    async def handle_async_request(self, request: httpx.Request) -> httpx.Response:
        return self._handler(request)


def _payload(results: list[dict[str, Any]]) -> dict[str, Any]:
    return {"page": 1, "results": results, "total_pages": 1, "total_results": len(results)}


def _attach(monkeypatch: pytest.MonkeyPatch, handler) -> None:
    transport = _MockTransport(handler)
    original_client = httpx.AsyncClient

    def _factory(*args: Any, **kwargs: Any) -> httpx.AsyncClient:
        kwargs["transport"] = transport
        return original_client(*args, **kwargs)

    monkeypatch.setattr(tmdb.httpx, "AsyncClient", _factory)


@pytest.mark.asyncio
async def test_exact_title_match(monkeypatch: pytest.MonkeyPatch) -> None:
    def handler(req: httpx.Request) -> httpx.Response:
        assert req.url.path == "/3/search/movie"
        return httpx.Response(
            200,
            json=_payload([{"id": 27205, "title": "Inception", "release_date": "2010-07-16"}]),
        )

    _attach(monkeypatch, handler)
    result = await tmdb.search_movie("Inception", None)
    assert result is not None
    assert result.tmdb_id == 27205
    assert result.canonical_title == "Inception"
    assert result.release_year == 2010


@pytest.mark.asyncio
async def test_year_pinned_match(monkeypatch: pytest.MonkeyPatch) -> None:
    seen_year: dict[str, Any] = {}

    def handler(req: httpx.Request) -> httpx.Response:
        params = req.url.params
        seen_year["primary"] = params.get("primary_release_year") or params.get("year")
        return httpx.Response(
            200,
            json=_payload([{"id": 1, "title": "Halloween", "release_date": "2018-10-19"}]),
        )

    _attach(monkeypatch, handler)
    result = await tmdb.search_movie("Halloween", 2018)
    assert seen_year["primary"] == "2018"
    assert result is not None
    assert result.release_year == 2018


@pytest.mark.asyncio
async def test_levenshtein_2_accepted(monkeypatch: pytest.MonkeyPatch) -> None:
    def handler(req: httpx.Request) -> httpx.Response:
        return httpx.Response(
            200,
            json=_payload([{"id": 27205, "title": "Inception", "release_date": "2010-07-16"}]),
        )

    _attach(monkeypatch, handler)
    result = await tmdb.search_movie("Inceptiom", None)
    assert result is not None
    assert result.tmdb_id == 27205


@pytest.mark.asyncio
async def test_fuzzy_beyond_threshold_rejected(monkeypatch: pytest.MonkeyPatch) -> None:
    def handler(req: httpx.Request) -> httpx.Response:
        return httpx.Response(
            200,
            json=_payload([{"id": 27205, "title": "Inception", "release_date": "2010-07-16"}]),
        )

    _attach(monkeypatch, handler)
    result = await tmdb.search_movie("Pulp Fiction", None)
    assert result is None


@pytest.mark.asyncio
async def test_no_match_returns_none(monkeypatch: pytest.MonkeyPatch) -> None:
    def handler(req: httpx.Request) -> httpx.Response:
        return httpx.Response(200, json=_payload([]))

    _attach(monkeypatch, handler)
    result = await tmdb.search_movie("Nonexistent Film 9000", None)
    assert result is None


@pytest.mark.asyncio
async def test_transport_error_raises_typed(monkeypatch: pytest.MonkeyPatch) -> None:
    def handler(req: httpx.Request) -> httpx.Response:
        raise httpx.ConnectError("boom")

    _attach(monkeypatch, handler)
    with pytest.raises(tmdb.TmdbError):
        await tmdb.search_movie("Anything", None)


def test_generate_split_queries() -> None:
    from src.tmdb import _generate_split_queries
    # Basic cases
    assert _generate_split_queries("The Dambusters") == [
        "The Dambusters",
        "The Dam busters",
        "The Damb usters",
        "The Dambu sters",
        "The Dambus ters",
        "The Dambust ers",
    ]
    assert _generate_split_queries("Starwars") == [
        "Starwars",
        "Sta rwars",
        "Star wars",
        "Starw ars",
    ]
    # Small words are not split
    assert _generate_split_queries("Gladi") == ["Gladi"]
    assert _generate_split_queries("") == [""]
