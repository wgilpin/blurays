"""Integration tests for wanted-list endpoints (US3)."""

from __future__ import annotations

from typing import Any

import httpx
import pytest

from src.models_db import WantedEntry
from src.tmdb import CanonicalFilm


@pytest.fixture
def stub_tmdb_id(monkeypatch):
    state = {"by_id": {}}

    async def fake_fetch_by_id(tmdb_id: int) -> CanonicalFilm | None:
        return state["by_id"].get(tmdb_id)

    from src import tmdb

    monkeypatch.setattr(tmdb, "fetch_by_id", fake_fetch_by_id)
    return state


def test_get_wanted_returns_list(client: Any, db_session: Any) -> None:
    db_session.add(
        WantedEntry(tmdb_id=155, canonical_title="The Dark Knight", release_year=2008)
    )
    db_session.flush()
    response = client.get("/api/wanted")
    assert response.status_code == 200
    body = response.json()
    assert len(body["wanted"]) == 1
    assert body["wanted"][0]["tmdb_id"] == 155


def test_post_wanted_201(client: Any, stub_tmdb_id: Any) -> None:
    stub_tmdb_id["by_id"][155] = CanonicalFilm(
        tmdb_id=155, canonical_title="The Dark Knight", release_year=2008
    )
    response = client.post("/api/wanted", json={"tmdb_id": 155})
    assert response.status_code == 201
    body = response.json()
    assert body["tmdb_id"] == 155
    assert body["canonical_title"] == "The Dark Knight"


def test_post_wanted_409_on_duplicate(client: Any, db_session: Any) -> None:
    db_session.add(
        WantedEntry(tmdb_id=155, canonical_title="The Dark Knight", release_year=2008)
    )
    db_session.flush()
    response = client.post("/api/wanted", json={"tmdb_id": 155})
    assert response.status_code == 409


def test_delete_wanted_204(client: Any, db_session: Any) -> None:
    row = WantedEntry(
        tmdb_id=155, canonical_title="The Dark Knight", release_year=2008
    )
    db_session.add(row)
    db_session.flush()
    response = client.delete(f"/api/wanted/{row.id}")
    assert response.status_code == 204


def test_tmdb_search_capped(
    client: Any, monkeypatch: pytest.MonkeyPatch
) -> None:
    captured = {"calls": []}

    class _Transport(httpx.AsyncBaseTransport):
        async def handle_async_request(self, request: httpx.Request) -> httpx.Response:
            captured["calls"].append(request.url.path)
            return httpx.Response(
                200,
                json={
                    "results": [
                        {"id": i, "title": f"F{i}", "release_date": "2020-01-01"}
                        for i in range(20)
                    ]
                },
            )

    from src import tmdb

    original_client = httpx.AsyncClient

    def _factory(*args: Any, **kwargs: Any) -> httpx.AsyncClient:
        kwargs["transport"] = _Transport()
        return original_client(*args, **kwargs)

    monkeypatch.setattr(tmdb.httpx, "AsyncClient", _factory)

    response = client.get("/api/tmdb/search", params={"q": "Foo"})
    assert response.status_code == 200
    body = response.json()
    assert len(body["results"]) <= 10


def test_tmdb_search_empty_results(
    client: Any, monkeypatch: pytest.MonkeyPatch
) -> None:
    class _Transport(httpx.AsyncBaseTransport):
        async def handle_async_request(self, request: httpx.Request) -> httpx.Response:
            return httpx.Response(200, json={"results": []})

    from src import tmdb

    original_client = httpx.AsyncClient

    def _factory(*args: Any, **kwargs: Any) -> httpx.AsyncClient:
        kwargs["transport"] = _Transport()
        return original_client(*args, **kwargs)

    monkeypatch.setattr(tmdb.httpx, "AsyncClient", _factory)

    response = client.get("/api/tmdb/search", params={"q": "Nonexistent"})
    assert response.status_code == 200
    assert response.json()["results"] == []
