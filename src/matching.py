"""Pure server-side bucketing of canonicalised spines against the catalogue.

Mirrors the client-side `bucketSpines()` semantics (contracts/client-storage.md)
so server and client agree at the algorithm level. The recognise endpoint
returns canonicalised spines and the browser does the actual classification
against IndexedDB; this module exists for unit testing and for any future
server-side fallback (per contracts/client-storage.md "Failure modes").
"""

from __future__ import annotations

from typing import Any, Literal, TypedDict

from pydantic import BaseModel

from src.catalogue import normalise_title
from src.recognition import RecognisedSpine


class BucketEntry(BaseModel):
    tmdb_id: int | None
    canonical_title: str
    release_year: int | None
    raw_title: str
    confidence: Literal["high", "medium", "low"]
    format_guess: Literal["bluray", "dvd"] | None
    wanted: bool


class UnrecognisedItem(BaseModel):
    raw_title: str
    confidence: Literal["high", "medium", "low"]


class ShopCheckResult(BaseModel):
    owned_bluray: list[BucketEntry]
    owned_dvd: list[BucketEntry]
    not_owned: list[BucketEntry]
    unrecognised: list[UnrecognisedItem]


class CanonicalisedSpine(TypedDict):
    spine: RecognisedSpine
    tmdb_id: int | None
    canonical_title: str | None
    release_year: int | None


def bucket_spines(
    canonicalised: list[CanonicalisedSpine] | list[dict[str, Any]],
    catalogue: list[dict[str, Any]],
    wanted: list[dict[str, Any]],
) -> ShopCheckResult:
    """Bucket canonicalised spines into owned-bluray / owned-dvd / not-owned / unrecognised.

    Match priority: tmdb_id when both sides have one, else normalised title.
    A spine still goes into `unrecognised` if and only if the recognition
    confidence is `low` AND it has no tmdb_id — i.e. we couldn't even read
    the title cleanly. Anything we have a title for either matches the
    catalogue (any format) or lands in `not_owned`.
    """
    cat_by_tmdb: dict[str, dict[str, Any]] = {}
    cat_by_title: dict[str, dict[str, Any]] = {}
    for e in catalogue:
        if e.get("tmdb_id") is not None:
            cat_by_tmdb[f"{e['tmdb_id']}:{e['format']}"] = e
        cat_by_title[f"{normalise_title(e['canonical_title'])}:{e['format']}"] = e

    wanted_by_id: dict[int, Any] = {}
    wanted_by_title: dict[str, Any] = {}
    for w in wanted:
        is_d = isinstance(w, dict)
        w_id = w.get("tmdb_id") if is_d else getattr(w, "tmdb_id", None)
        w_title = w.get("canonical_title") if is_d else getattr(w, "canonical_title", None)
        if w_id is not None:
            wanted_by_id[w_id] = w
        if w_title:
            wanted_by_title[normalise_title(w_title)] = w

    owned_bluray: list[BucketEntry] = []
    owned_dvd: list[BucketEntry] = []
    not_owned: list[BucketEntry] = []
    unrecognised: list[UnrecognisedItem] = []

    def _lookup(fmt: str, tmdb_id: int | None, norm: str) -> dict[str, Any] | None:
        if tmdb_id is not None:
            hit = cat_by_tmdb.get(f"{tmdb_id}:{fmt}")
            if hit is not None:
                return hit
        return cat_by_title.get(f"{norm}:{fmt}")

    for item in canonicalised:
        spine: RecognisedSpine = item["spine"]
        tmdb_id = item.get("tmdb_id")
        canon_title = item.get("canonical_title") or spine.raw_title
        release_year = item.get("release_year") or 0

        if not canon_title and tmdb_id is None:
            unrecognised.append(
                UnrecognisedItem(raw_title=spine.raw_title, confidence=spine.confidence)
            )
            continue

        norm = normalise_title(canon_title)
        bluray_hit = _lookup("bluray", tmdb_id, norm)
        dvd_hit = _lookup("dvd", tmdb_id, norm)
        is_owned = bluray_hit is not None or dvd_hit is not None

        # Look up in wanted list
        wanted_entry = None
        if tmdb_id is not None:
            wanted_entry = wanted_by_id.get(tmdb_id)
        if wanted_entry is None:
            wanted_entry = wanted_by_title.get(norm)

        wanted_flag = False
        if wanted_entry is not None:
            if isinstance(wanted_entry, dict):
                wanted_format = wanted_entry.get("format")
            else:
                wanted_format = getattr(wanted_entry, "format", None)

            if not wanted_format:
                wanted_flag = not is_owned
            elif wanted_format == "bluray":
                wanted_flag = (spine.format_guess == "bluray") and (bluray_hit is None)
            elif wanted_format == "dvd":
                wanted_flag = (spine.format_guess == "dvd") and (dvd_hit is None)

        entry = BucketEntry(
            tmdb_id=tmdb_id,
            canonical_title=canon_title,
            release_year=release_year if release_year else None,
            raw_title=spine.raw_title,
            confidence=spine.confidence,
            format_guess=spine.format_guess,
            wanted=wanted_flag,
        )

        if bluray_hit is not None:
            owned_bluray.append(entry)
        elif dvd_hit is not None:
            owned_dvd.append(entry)
        else:
            not_owned.append(entry)

    return ShopCheckResult(
        owned_bluray=owned_bluray,
        owned_dvd=owned_dvd,
        not_owned=not_owned,
        unrecognised=unrecognised,
    )
