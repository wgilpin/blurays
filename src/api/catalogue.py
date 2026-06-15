"""Catalogue API: GET /api/catalogue/snapshot (US1) + write-side endpoints (US2)."""

from __future__ import annotations

import hashlib
import json
import logging
from datetime import UTC, datetime
from typing import Any
from uuid import UUID

from fastapi import APIRouter, Depends, Header, HTTPException, Response
from sqlalchemy.orm import Session

from src.catalogue import (
    CatalogueEntryInput,
    CatalogueValidationError,
    add_entry,
    delete_entry,
    read_catalogue,
    read_wanted,
    replace_catalogue,
    update_entry,
)
from src.db import get_session
from src.models_api import (
    CatalogueEntryCreate,
    CatalogueEntryOut,
    CatalogueEntryPatch,
    CatalogueReplaceRequest,
    CatalogueReplaceResponse,
    CatalogueSnapshot,
    CatalogueSnapshotEntry,
    WantedSnapshotEntry,
)

log = logging.getLogger(__name__)
router = APIRouter(prefix="/api/catalogue")


def _build_snapshot(session: Session) -> CatalogueSnapshot:
    entries = read_catalogue(session)
    wanted = read_wanted(session)
    generated_at = datetime.now(UTC).isoformat(timespec="seconds").replace("+00:00", "Z")

    payload_for_hash = {
        "entries": [
            {
                "id": str(e.id),
                "tmdb_id": e.tmdb_id,
                "title": e.canonical_title,
                "year": e.release_year,
                "format": e.format,
            }
            for e in entries
        ],
        "wanted": [
            {
                "tmdb_id": w.tmdb_id,
                "format": w.format,
            }
            for w in wanted
        ],
    }
    digest = hashlib.sha256(json.dumps(payload_for_hash, sort_keys=True).encode()).hexdigest()[:8]
    version = f"v1-{generated_at}-{digest}"

    return CatalogueSnapshot(
        version=version,
        generated_at=generated_at,
        entries=[
            CatalogueSnapshotEntry(
                id=e.id,
                tmdb_id=e.tmdb_id,
                format=e.format,  # type: ignore[arg-type]
                canonical_title=e.canonical_title,
                release_year=e.release_year,
            )
            for e in entries
        ],
        wanted=[
            WantedSnapshotEntry(
                tmdb_id=w.tmdb_id,
                canonical_title=w.canonical_title,
                release_year=w.release_year,
                format=w.format,  # type: ignore[arg-type]
            )
            for w in wanted
        ],
    )


@router.get("/snapshot")
def get_snapshot(
    response: Response,
    if_none_match: str | None = Header(default=None, alias="If-None-Match"),
    session: Session = Depends(get_session),
) -> Any:
    snapshot = _build_snapshot(session)
    quoted = f'"{snapshot.version}"'

    if if_none_match is not None and if_none_match.strip('"') == snapshot.version:
        return Response(status_code=304, headers={"ETag": quoted})

    response.headers["ETag"] = quoted
    response.headers["Cache-Control"] = "no-cache, must-revalidate"
    return snapshot


# ----- US2 write-side -----


@router.post("/replace", response_model=CatalogueReplaceResponse)
def post_replace(
    payload: CatalogueReplaceRequest,
    session: Session = Depends(get_session),
) -> CatalogueReplaceResponse:
    try:
        replaced = replace_catalogue(
            session,
            [
                CatalogueEntryInput(
                    canonical_title=e.canonical_title,
                    format=e.format,
                    source_confidence=e.source_confidence,
                    tmdb_id=e.tmdb_id,
                    release_year=e.release_year,
                )
                for e in payload.entries
            ],
        )
    except CatalogueValidationError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    session.commit()
    snapshot = _build_snapshot(session)
    return CatalogueReplaceResponse(replaced=replaced, snapshot_version=snapshot.version)


@router.post("/entry", response_model=CatalogueEntryOut, status_code=201)
def post_entry(
    payload: CatalogueEntryCreate,
    session: Session = Depends(get_session),
) -> CatalogueEntryOut:
    try:
        row = add_entry(
            session,
            canonical_title=payload.canonical_title,
            format=payload.format,
            source_confidence=payload.source_confidence,
            tmdb_id=payload.tmdb_id,
            release_year=payload.release_year,
        )
    except CatalogueValidationError as exc:
        if "duplicate" in str(exc):
            raise HTTPException(status_code=409, detail=str(exc)) from exc
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    session.commit()
    return CatalogueEntryOut(
        id=row.id,
        tmdb_id=row.tmdb_id,
        format=row.format,  # type: ignore[arg-type]
        canonical_title=row.canonical_title,
        release_year=row.release_year,
        source_confidence=row.source_confidence,  # type: ignore[arg-type]
    )


@router.patch("/entry/{entry_id}", response_model=CatalogueEntryOut)
def patch_entry(
    entry_id: UUID,
    payload: CatalogueEntryPatch,
    session: Session = Depends(get_session),
) -> CatalogueEntryOut:
    try:
        row = update_entry(
            session,
            entry_id=entry_id,
            canonical_title=payload.canonical_title,
            release_year=payload.release_year,
            format=payload.format,
            tmdb_id=payload.tmdb_id,
        )
    except CatalogueValidationError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc
    session.commit()
    return CatalogueEntryOut(
        id=row.id,
        tmdb_id=row.tmdb_id,
        format=row.format,  # type: ignore[arg-type]
        canonical_title=row.canonical_title,
        release_year=row.release_year,
        source_confidence=row.source_confidence,  # type: ignore[arg-type]
    )


@router.delete("/entry/{entry_id}", status_code=204)
def delete_entry_route(
    entry_id: UUID,
    session: Session = Depends(get_session),
) -> Response:
    try:
        delete_entry(session, entry_id=entry_id)
    except CatalogueValidationError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc
    session.commit()
    return Response(status_code=204)
