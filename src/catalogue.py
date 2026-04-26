"""Catalogue read/replace/edit business logic.

Pure-where-possible. DB session is passed in by the caller; commit/rollback
is the caller's responsibility (matches FastAPI dependency conventions).
"""

from __future__ import annotations

import logging
from dataclasses import dataclass
from typing import Literal
from uuid import UUID

from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from src.models_db import CatalogueEntry, WantedEntry

log = logging.getLogger(__name__)

Format = Literal["dvd", "bluray"]
Confidence = Literal["high", "medium", "low"]


@dataclass(frozen=True, slots=True)
class CatalogueEntryInput:
    canonical_title: str
    format: Format
    source_confidence: Confidence
    tmdb_id: int | None = None
    release_year: int | None = None


class CatalogueValidationError(Exception):
    """Raised when a catalogue write would violate a business invariant."""


def read_catalogue(session: Session) -> list[CatalogueEntry]:
    return list(session.execute(select(CatalogueEntry)).scalars())


def read_wanted(session: Session) -> list[WantedEntry]:
    return list(session.execute(select(WantedEntry)).scalars())


def normalise_title(title: str) -> str:
    """Canonicalise a title for fuzzy matching (case + punctuation stripped)."""
    import re

    return re.sub(r"\s+", " ", re.sub(r"[^\w\s]+", " ", title.casefold())).strip()


def replace_catalogue(
    session: Session,
    entries: list[CatalogueEntryInput],
) -> int:
    """Atomic full re-seed: DELETE all + bulk INSERT inside one transaction."""
    seen_tmdb: set[tuple[int, str]] = set()
    seen_title: set[tuple[str, str]] = set()
    for e in entries:
        if e.tmdb_id is not None:
            key = (e.tmdb_id, e.format)
            if key in seen_tmdb:
                raise CatalogueValidationError(
                    f"duplicate (tmdb_id, format) in input: {key}"
                )
            seen_tmdb.add(key)
        else:
            tkey = (normalise_title(e.canonical_title), e.format)
            if tkey in seen_title:
                raise CatalogueValidationError(
                    f"duplicate (title, format) in input: {tkey}"
                )
            seen_title.add(tkey)

    resolved = [
        CatalogueEntry(
            tmdb_id=e.tmdb_id,
            canonical_title=e.canonical_title,
            release_year=e.release_year,
            format=e.format,
            source_confidence=e.source_confidence,
        )
        for e in entries
    ]

    session.execute(delete(CatalogueEntry))
    session.add_all(resolved)
    session.flush()
    log.info("replace_catalogue replaced=%d", len(resolved))
    return len(resolved)


def add_entry(
    session: Session,
    *,
    canonical_title: str,
    format: Format,
    source_confidence: Confidence,
    tmdb_id: int | None = None,
    release_year: int | None = None,
) -> CatalogueEntry:
    if tmdb_id is not None:
        existing = session.execute(
            select(CatalogueEntry).where(
                CatalogueEntry.tmdb_id == tmdb_id, CatalogueEntry.format == format
            )
        ).scalar_one_or_none()
        if existing is not None:
            raise CatalogueValidationError(
                f"duplicate (tmdb_id={tmdb_id}, format={format})"
            )
    else:
        norm = normalise_title(canonical_title)
        for row in session.execute(
            select(CatalogueEntry).where(CatalogueEntry.format == format)
        ).scalars():
            if row.tmdb_id is None and normalise_title(row.canonical_title) == norm:
                raise CatalogueValidationError(
                    f"duplicate (title={canonical_title!r}, format={format})"
                )
    row = CatalogueEntry(
        tmdb_id=tmdb_id,
        canonical_title=canonical_title,
        release_year=release_year,
        format=format,
        source_confidence=source_confidence,
    )
    session.add(row)
    session.flush()
    log.info(
        "add_entry tmdb_id=%s format=%s title=%r",
        tmdb_id,
        format,
        canonical_title,
    )
    return row


def update_entry(
    session: Session,
    *,
    entry_id: UUID,
    canonical_title: str | None = None,
    release_year: int | None = None,
    format: Format | None = None,
    tmdb_id: int | None = None,
) -> CatalogueEntry:
    row = session.get(CatalogueEntry, entry_id)
    if row is None:
        raise CatalogueValidationError(f"unknown entry id {entry_id}")
    if canonical_title is not None:
        row.canonical_title = canonical_title
    if release_year is not None:
        row.release_year = release_year
    if format is not None:
        row.format = format
    if tmdb_id is not None:
        row.tmdb_id = tmdb_id
    session.flush()
    log.info("update_entry id=%s", entry_id)
    return row


def delete_entry(session: Session, *, entry_id: UUID) -> None:
    row = session.get(CatalogueEntry, entry_id)
    if row is None:
        raise CatalogueValidationError(f"unknown entry id {entry_id}")
    session.delete(row)
    session.flush()
    log.info("delete_entry id=%s", entry_id)
