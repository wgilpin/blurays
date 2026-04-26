"""Integration tests for catalogue write-side endpoints (US2)."""

from __future__ import annotations

from typing import Any

from src.models_db import CatalogueEntry


def test_replace_happy_path(client: Any) -> None:
    response = client.post(
        "/api/catalogue/replace",
        json={
            "entries": [
                {
                    "tmdb_id": 27205,
                    "canonical_title": "Inception",
                    "release_year": 2010,
                    "format": "bluray",
                    "source_confidence": "high",
                }
            ]
        },
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["replaced"] == 1
    assert "snapshot_version" in body


def test_replace_accepts_entries_without_tmdb_id(client: Any) -> None:
    response = client.post(
        "/api/catalogue/replace",
        json={
            "entries": [
                {
                    "canonical_title": "Mad Men Season One",
                    "format": "dvd",
                    "source_confidence": "high",
                }
            ]
        },
    )
    assert response.status_code == 200
    assert response.json()["replaced"] == 1


def test_replace_rejects_duplicates(client: Any) -> None:
    response = client.post(
        "/api/catalogue/replace",
        json={
            "entries": [
                {
                    "tmdb_id": 1,
                    "canonical_title": "A",
                    "release_year": 2000,
                    "format": "bluray",
                    "source_confidence": "high",
                },
                {
                    "tmdb_id": 1,
                    "canonical_title": "A again",
                    "release_year": 2000,
                    "format": "bluray",
                    "source_confidence": "high",
                },
            ]
        },
    )
    assert response.status_code == 400


def test_post_entry_201(client: Any) -> None:
    response = client.post(
        "/api/catalogue/entry",
        json={
            "tmdb_id": 27205,
            "canonical_title": "Inception",
            "release_year": 2010,
            "format": "bluray",
            "source_confidence": "high",
        },
    )
    assert response.status_code == 201
    body = response.json()
    assert body["tmdb_id"] == 27205
    assert body["canonical_title"] == "Inception"


def test_post_entry_409_on_duplicate(client: Any, db_session: Any) -> None:
    db_session.add(
        CatalogueEntry(
            tmdb_id=27205,
            canonical_title="Inception",
            release_year=2010,
            format="bluray",
            source_confidence="high",
        )
    )
    db_session.flush()
    response = client.post(
        "/api/catalogue/entry",
        json={
            "tmdb_id": 27205,
            "canonical_title": "Inception",
            "release_year": 2010,
            "format": "bluray",
            "source_confidence": "high",
        },
    )
    assert response.status_code == 409


def test_patch_entry_changes_fields(client: Any, db_session: Any) -> None:
    row = CatalogueEntry(
        tmdb_id=1,
        canonical_title="Foo",
        release_year=2000,
        format="dvd",
        source_confidence="high",
    )
    db_session.add(row)
    db_session.flush()
    response = client.patch(
        f"/api/catalogue/entry/{row.id}",
        json={
            "canonical_title": "Foo Bar",
            "release_year": 2001,
            "format": "bluray",
        },
    )
    assert response.status_code == 200
    body = response.json()
    assert body["canonical_title"] == "Foo Bar"
    assert body["release_year"] == 2001
    assert body["format"] == "bluray"


def test_delete_entry_204(client: Any, db_session: Any) -> None:
    row = CatalogueEntry(
        tmdb_id=1,
        canonical_title="Foo",
        release_year=2000,
        format="dvd",
        source_confidence="high",
    )
    db_session.add(row)
    db_session.flush()
    response = client.delete(f"/api/catalogue/entry/{row.id}")
    assert response.status_code == 204
