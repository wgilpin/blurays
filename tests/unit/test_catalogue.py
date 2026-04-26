"""Tests for src.catalogue write-side functions (US2)."""

from __future__ import annotations

import pytest

from src.catalogue import (
    CatalogueEntryInput,
    CatalogueValidationError,
    add_entry,
    delete_entry,
    normalise_title,
    read_catalogue,
    replace_catalogue,
    update_entry,
)
from src.models_db import CatalogueEntry


def test_normalise_title_strips_punct_and_case() -> None:
    assert normalise_title("The Dark Knight!") == "the dark knight"
    assert normalise_title("  Inception  ") == "inception"


def test_replace_atomically_inserts_and_clears(db_session) -> None:
    db_session.add(
        CatalogueEntry(
            tmdb_id=1,
            canonical_title="Old",
            release_year=1999,
            format="dvd",
            source_confidence="high",
        )
    )
    db_session.flush()

    n = replace_catalogue(
        db_session,
        [
            CatalogueEntryInput(
                canonical_title="Inception",
                format="bluray",
                source_confidence="high",
                tmdb_id=27205,
                release_year=2010,
            ),
            CatalogueEntryInput(
                canonical_title="Pulp Fiction",
                format="dvd",
                source_confidence="medium",
                tmdb_id=680,
                release_year=1994,
            ),
        ],
    )
    assert n == 2
    rows = read_catalogue(db_session)
    assert {r.canonical_title for r in rows} == {"Inception", "Pulp Fiction"}


def test_replace_accepts_entries_without_tmdb_id(db_session) -> None:
    n = replace_catalogue(
        db_session,
        [
            CatalogueEntryInput(
                canonical_title="Mad Men Season One",
                format="dvd",
                source_confidence="high",
            ),
            CatalogueEntryInput(
                canonical_title="The Black Arrows",
                format="bluray",
                source_confidence="medium",
            ),
        ],
    )
    assert n == 2
    rows = read_catalogue(db_session)
    assert all(r.tmdb_id is None for r in rows)


def test_replace_rejects_duplicate_tmdb_id(db_session) -> None:
    with pytest.raises(CatalogueValidationError):
        replace_catalogue(
            db_session,
            [
                CatalogueEntryInput(
                    canonical_title="A",
                    format="bluray",
                    source_confidence="high",
                    tmdb_id=1,
                    release_year=2000,
                ),
                CatalogueEntryInput(
                    canonical_title="A again",
                    format="bluray",
                    source_confidence="high",
                    tmdb_id=1,
                    release_year=2000,
                ),
            ],
        )


def test_replace_rejects_duplicate_title_when_tmdb_null(db_session) -> None:
    with pytest.raises(CatalogueValidationError):
        replace_catalogue(
            db_session,
            [
                CatalogueEntryInput(
                    canonical_title="Mad Men Season One",
                    format="dvd",
                    source_confidence="high",
                ),
                CatalogueEntryInput(
                    canonical_title="MAD MEN SEASON ONE",
                    format="dvd",
                    source_confidence="high",
                ),
            ],
        )


def test_replace_validation_error_leaves_prior_intact(db_session) -> None:
    db_session.add(
        CatalogueEntry(
            tmdb_id=1,
            canonical_title="Survivor",
            release_year=2000,
            format="dvd",
            source_confidence="high",
        )
    )
    db_session.flush()

    with pytest.raises(CatalogueValidationError):
        replace_catalogue(
            db_session,
            [
                CatalogueEntryInput(
                    canonical_title="X",
                    format="bluray",
                    source_confidence="high",
                    tmdb_id=2,
                    release_year=2000,
                ),
                CatalogueEntryInput(
                    canonical_title="X again",
                    format="bluray",
                    source_confidence="high",
                    tmdb_id=2,
                    release_year=2000,
                ),
            ],
        )

    rows = read_catalogue(db_session)
    assert {r.tmdb_id for r in rows} == {1}


def test_add_entry_rejects_duplicate_tmdb(db_session) -> None:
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
    with pytest.raises(CatalogueValidationError):
        add_entry(
            db_session,
            canonical_title="Inception",
            format="bluray",
            source_confidence="high",
            tmdb_id=27205,
            release_year=2010,
        )


def test_add_entry_rejects_duplicate_title_when_tmdb_null(db_session) -> None:
    db_session.add(
        CatalogueEntry(
            tmdb_id=None,
            canonical_title="Mad Men Season One",
            release_year=None,
            format="dvd",
            source_confidence="high",
        )
    )
    db_session.flush()
    with pytest.raises(CatalogueValidationError):
        add_entry(
            db_session,
            canonical_title="MAD MEN Season One",
            format="dvd",
            source_confidence="high",
        )


def test_update_entry_changes_fields(db_session) -> None:
    row = CatalogueEntry(
        tmdb_id=1,
        canonical_title="Foo",
        release_year=2000,
        format="dvd",
        source_confidence="high",
    )
    db_session.add(row)
    db_session.flush()
    updated = update_entry(
        db_session,
        entry_id=row.id,
        canonical_title="Foo Bar",
        release_year=2001,
        format="bluray",
    )
    assert updated.canonical_title == "Foo Bar"
    assert updated.release_year == 2001
    assert updated.format == "bluray"


def test_delete_entry_removes_row(db_session) -> None:
    row = CatalogueEntry(
        tmdb_id=1,
        canonical_title="Foo",
        release_year=2000,
        format="dvd",
        source_confidence="high",
    )
    db_session.add(row)
    db_session.flush()
    delete_entry(db_session, entry_id=row.id)
    assert read_catalogue(db_session) == []
