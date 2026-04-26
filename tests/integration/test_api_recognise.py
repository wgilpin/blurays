"""Integration tests for POST /api/recognise (US1)."""

from __future__ import annotations

from typing import Any

from src.recognition import RecognisedSpine
from src.tmdb import CanonicalFilm


def _png_bytes() -> bytes:
    # 1x1 PNG (smallest valid).
    return bytes.fromhex(
        "89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c489"
        "0000000d49444154789c63000100000005000100000a2d4f9b0000000049454e44ae426082"
    )


def test_recognise_happy_path(
    client: Any, mock_gemini: dict[str, Any], mock_tmdb: dict[str, Any]
) -> None:
    mock_gemini["return_value"] = [
        RecognisedSpine(
            raw_title="Inception", year=2010, format_guess="bluray", confidence="high"
        ),
        RecognisedSpine(
            raw_title="Pulp Fiction", year=None, format_guess="dvd", confidence="medium"
        ),
        RecognisedSpine(raw_title="????", year=None, format_guess=None, confidence="low"),
    ]
    mock_tmdb["results"] = {
        "Inception": CanonicalFilm(
            tmdb_id=27205, canonical_title="Inception", release_year=2010
        ),
        "Pulp Fiction": CanonicalFilm(
            tmdb_id=680, canonical_title="Pulp Fiction", release_year=1994
        ),
    }

    response = client.post(
        "/api/recognise",
        files={"photo": ("shelf.png", _png_bytes(), "image/png")},
        data={"purpose": "shop_check"},
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert "spines" in body
    assert "audit_id" in body
    canonicalised = [s for s in body["spines"] if s["tmdb_id"] is not None]
    assert len(canonicalised) == 2
    titles = {s["canonical_title"] for s in canonicalised}
    assert titles == {"Inception", "Pulp Fiction"}


def test_recognise_writes_audit_log(
    client: Any, mock_gemini: dict[str, Any], mock_tmdb: dict[str, Any], db_session
) -> None:
    mock_gemini["return_value"] = []
    response = client.post(
        "/api/recognise",
        files={"photo": ("shelf.png", _png_bytes(), "image/png")},
        data={"purpose": "shop_check"},
    )
    assert response.status_code == 200
    from src.models_db import RecognitionAuditLog

    rows = db_session.query(RecognitionAuditLog).all()
    assert len(rows) == 1
    assert rows[0].purpose == "shop_check"
    assert rows[0].photo_bytes == len(_png_bytes())


def test_recognise_returns_502_on_gemini_error(
    client: Any, mock_gemini: dict[str, Any], mock_tmdb: dict[str, Any]
) -> None:
    from src.recognition import RecognitionCallError

    mock_gemini["raise"] = RecognitionCallError("boom")
    response = client.post(
        "/api/recognise",
        files={"photo": ("shelf.png", _png_bytes(), "image/png")},
        data={"purpose": "shop_check"},
    )
    assert response.status_code == 502


def test_recognise_returns_400_on_missing_photo(client: Any) -> None:
    response = client.post("/api/recognise", data={"purpose": "shop_check"})
    assert response.status_code in (400, 422)
