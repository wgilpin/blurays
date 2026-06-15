"""Pydantic v2 wire models for the JSON API.

Schema mirrors specs/001-blu-ray-dedup-app/contracts/http-api.md.
"""

from __future__ import annotations

from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field

Format = Literal["dvd", "bluray"]
Confidence = Literal["high", "medium", "low"]
Purpose = Literal["seed", "shop_check"]


# ----- /api/recognise -----


class RecognisedSpineOut(BaseModel):
    raw_title: str
    year_guess: int | None
    format_guess: Format | None
    confidence: Confidence
    tmdb_id: int | None
    canonical_title: str | None
    release_year: int | None


class UnrecognisedItem(BaseModel):
    reason: str
    raw_text: str


class RecogniseResponse(BaseModel):
    spines: list[RecognisedSpineOut]
    unrecognised: list[UnrecognisedItem]
    audit_id: UUID


# ----- /api/catalogue/snapshot -----


class CatalogueSnapshotEntry(BaseModel):
    id: UUID
    tmdb_id: int | None
    format: Format
    canonical_title: str
    release_year: int | None


class WantedSnapshotEntry(BaseModel):
    tmdb_id: int
    canonical_title: str
    release_year: int
    format: Format | None = None


class CatalogueSnapshot(BaseModel):
    version: str
    generated_at: str
    entries: list[CatalogueSnapshotEntry]
    wanted: list[WantedSnapshotEntry]


# ----- /api/catalogue write-side (US2) -----


class CatalogueEntryCreate(BaseModel):
    tmdb_id: int | None = None
    canonical_title: str
    release_year: int | None = None
    format: Format
    source_confidence: Confidence


class CatalogueReplaceRequest(BaseModel):
    entries: list[CatalogueEntryCreate]


class CatalogueReplaceResponse(BaseModel):
    replaced: int
    snapshot_version: str


class CatalogueEntryPatch(BaseModel):
    canonical_title: str | None = None
    release_year: int | None = None
    format: Format | None = None
    tmdb_id: int | None = None


class CatalogueEntryOut(BaseModel):
    id: UUID
    tmdb_id: int | None
    format: Format
    canonical_title: str
    release_year: int | None
    source_confidence: Confidence


# ----- /api/wanted (US3) -----


class WantedEntryCreate(BaseModel):
    tmdb_id: int
    format: Format | None = None


class WantedEntryOut(BaseModel):
    id: UUID
    tmdb_id: int
    canonical_title: str
    release_year: int
    format: Format | None = None


class WantedListResponse(BaseModel):
    wanted: list[WantedEntryOut]


class TmdbSearchHit(BaseModel):
    tmdb_id: int
    title: str
    release_year: int | None


class TmdbSearchResponse(BaseModel):
    results: list[TmdbSearchHit] = Field(default_factory=list)
