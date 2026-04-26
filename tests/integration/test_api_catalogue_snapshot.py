"""Integration tests for GET /api/catalogue/snapshot (US1)."""

from __future__ import annotations

from typing import Any

from src.models_db import CatalogueEntry


def _seed(db_session: Any) -> None:
    db_session.add_all(
        [
            CatalogueEntry(
                tmdb_id=27205,
                canonical_title="Inception",
                release_year=2010,
                format="bluray",
                source_confidence="high",
            ),
            CatalogueEntry(
                tmdb_id=680,
                canonical_title="Pulp Fiction",
                release_year=1994,
                format="dvd",
                source_confidence="high",
            ),
        ]
    )
    db_session.flush()


def test_snapshot_happy_path(client: Any, db_session: Any) -> None:
    _seed(db_session)
    response = client.get("/api/catalogue/snapshot")
    assert response.status_code == 200
    body = response.json()
    assert "version" in body
    assert "generated_at" in body
    assert "entries" in body
    assert "wanted" in body
    assert len(body["entries"]) == 2
    titles = {e["canonical_title"] for e in body["entries"]}
    assert titles == {"Inception", "Pulp Fiction"}


def test_snapshot_etag_matches_version(client: Any, db_session: Any) -> None:
    _seed(db_session)
    response = client.get("/api/catalogue/snapshot")
    assert response.status_code == 200
    etag = response.headers.get("etag")
    assert etag is not None
    body = response.json()
    assert etag.strip('"') == body["version"]


def test_snapshot_if_none_match_returns_304(client: Any, db_session: Any) -> None:
    _seed(db_session)
    first = client.get("/api/catalogue/snapshot")
    version = first.json()["version"]
    second = client.get(
        "/api/catalogue/snapshot", headers={"If-None-Match": version}
    )
    assert second.status_code == 304


def test_snapshot_empty_catalogue(client: Any) -> None:
    response = client.get("/api/catalogue/snapshot")
    assert response.status_code == 200
    body = response.json()
    assert body["entries"] == []
    assert body["wanted"] == []
