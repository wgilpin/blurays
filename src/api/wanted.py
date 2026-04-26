"""Wanted-list API endpoints + TMDB search proxy (US3)."""

from __future__ import annotations

import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, Response
from sqlalchemy import select
from sqlalchemy.orm import Session

from src import tmdb
from src.db import get_session
from src.models_api import (
    TmdbSearchHit,
    TmdbSearchResponse,
    WantedEntryCreate,
    WantedEntryOut,
    WantedListResponse,
)
from src.models_db import WantedEntry
from src.tmdb import TmdbError

log = logging.getLogger(__name__)
router = APIRouter(prefix="/api")


@router.get("/wanted", response_model=WantedListResponse)
def get_wanted(session: Session = Depends(get_session)) -> WantedListResponse:
    rows = list(session.execute(select(WantedEntry)).scalars())
    return WantedListResponse(
        wanted=[
            WantedEntryOut(
                id=row.id,
                tmdb_id=row.tmdb_id,
                canonical_title=row.canonical_title,
                release_year=row.release_year,
            )
            for row in rows
        ]
    )


@router.post("/wanted", response_model=WantedEntryOut, status_code=201)
async def post_wanted(
    payload: WantedEntryCreate,
    session: Session = Depends(get_session),
) -> WantedEntryOut:
    existing = session.execute(
        select(WantedEntry).where(WantedEntry.tmdb_id == payload.tmdb_id)
    ).scalar_one_or_none()
    if existing is not None:
        raise HTTPException(status_code=409, detail="already on wanted list")

    canon = await tmdb.fetch_by_id(payload.tmdb_id)
    if canon is None:
        raise HTTPException(status_code=400, detail=f"unknown tmdb_id {payload.tmdb_id}")

    row = WantedEntry(
        tmdb_id=payload.tmdb_id,
        canonical_title=canon.canonical_title,
        release_year=canon.release_year,
    )
    session.add(row)
    session.flush()
    session.commit()
    log.info("post_wanted tmdb_id=%d", payload.tmdb_id)
    return WantedEntryOut(
        id=row.id,
        tmdb_id=row.tmdb_id,
        canonical_title=row.canonical_title,
        release_year=row.release_year,
    )


@router.delete("/wanted/{entry_id}", status_code=204)
def delete_wanted(
    entry_id: UUID,
    session: Session = Depends(get_session),
) -> Response:
    row = session.get(WantedEntry, entry_id)
    if row is None:
        raise HTTPException(status_code=404, detail="unknown wanted entry")
    session.delete(row)
    session.commit()
    log.info("delete_wanted id=%s", entry_id)
    return Response(status_code=204)


@router.get("/tmdb/search", response_model=TmdbSearchResponse)
async def tmdb_search(q: str = Query(min_length=1)) -> TmdbSearchResponse:
    try:
        hits = await tmdb.search_raw(q, limit=10)
    except TmdbError as exc:
        raise HTTPException(status_code=502, detail=str(exc)) from exc
    return TmdbSearchResponse(
        results=[
            TmdbSearchHit(tmdb_id=h.tmdb_id, title=h.title, release_year=h.release_year)
            for h in hits
        ]
    )
