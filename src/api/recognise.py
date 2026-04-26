"""POST /api/recognise — multipart photo upload, returns canonicalised spines."""

from __future__ import annotations

import logging
import time
from typing import Literal

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile
from sqlalchemy.orm import Session

from src import recognition, tmdb
from src.db import get_session
from src.models_api import RecognisedSpineOut, RecogniseResponse
from src.models_db import RecognitionAuditLog
from src.recognition import (
    RecognisedSpine,
    RecognitionCallError,
    RecognitionParseError,
)
from src.settings import get_settings
from src.spine_text import split_compilation, strip_possessive_prefix
from src.tmdb import CanonicalFilm, TmdbError

log = logging.getLogger(__name__)
router = APIRouter(prefix="/api")

_MAX_BYTES = 8 * 1024 * 1024


async def _try_search(query: str, year: int | None) -> CanonicalFilm | None:
    try:
        return await tmdb.search_movie(query, year)
    except TmdbError as exc:
        log.warning("recognise: tmdb lookup failed for %r: %s", query, exc)
        return None


async def _canonicalise(raw_title: str, year: int | None) -> CanonicalFilm | None:
    """Try the raw title; on miss, retry with the possessive prefix stripped."""
    canon = await _try_search(raw_title, year)
    if canon is not None:
        return canon
    fallback = strip_possessive_prefix(raw_title)
    if fallback is None:
        return None
    log.info("recognise: retrying with stripped title %r → %r", raw_title, fallback)
    return await _try_search(fallback, year)


@router.post("/recognise", response_model=RecogniseResponse)
async def post_recognise(
    photo: UploadFile = File(...),
    purpose: Literal["seed", "shop_check"] = Form(...),
    session: Session = Depends(get_session),
) -> RecogniseResponse:
    image_bytes = await photo.read()
    if not image_bytes:
        raise HTTPException(status_code=400, detail="empty photo body")
    if len(image_bytes) > _MAX_BYTES:
        raise HTTPException(status_code=413, detail="photo too large")

    started = time.monotonic()
    settings = get_settings()
    model_name = settings.gemini_model
    gemini_status = "ok"
    spines: list[RecognisedSpine] = []
    try:
        spines = await recognition.call_gemini(image_bytes, model_name)
    except RecognitionParseError as exc:
        log.warning("recognise: gemini parse error: %s", exc)
        gemini_status = f"parse_error:{exc}"
    except RecognitionCallError as exc:
        log.warning("recognise: gemini call error (will return 502): %s", exc)
        gemini_status = f"call_error:{exc}"

    tmdb_lookups = 0
    out_spines: list[RecognisedSpineOut] = []
    for spine in spines:
        parts = split_compilation(spine.raw_title)
        for part in parts:
            canon: CanonicalFilm | None = None
            if spine.confidence != "low":
                tmdb_lookups += 1
                canon = await _canonicalise(part, spine.year)
            out_spines.append(
                RecognisedSpineOut(
                    raw_title=part,
                    year_guess=spine.year,
                    format_guess=spine.format_guess,
                    confidence=spine.confidence,
                    tmdb_id=canon.tmdb_id if canon else None,
                    canonical_title=canon.canonical_title if canon else None,
                    release_year=canon.release_year if canon else None,
                )
            )

    duration_ms = int((time.monotonic() - started) * 1000)
    audit_row = RecognitionAuditLog(
        purpose=purpose,
        photo_bytes=len(image_bytes),
        model_name=model_name,
        gemini_status=gemini_status,
        spines_returned=len(spines),
        tmdb_lookups=tmdb_lookups,
        duration_ms=duration_ms,
    )
    session.add(audit_row)
    session.flush()
    audit_id = audit_row.id
    session.commit()

    log.info(
        "recognise purpose=%s bytes=%d model=%s status=%s spines=%d tmdb=%d duration_ms=%d",
        purpose,
        len(image_bytes),
        model_name,
        gemini_status,
        len(spines),
        tmdb_lookups,
        duration_ms,
    )

    if gemini_status.startswith("call_error:"):
        raise HTTPException(status_code=502, detail="recognition service unavailable")

    return RecogniseResponse(
        spines=out_spines,
        unrecognised=[],
        audit_id=audit_id,
    )
