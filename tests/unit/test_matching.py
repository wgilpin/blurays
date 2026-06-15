"""Tests for src.matching.bucket_spines (US1)."""

from __future__ import annotations

from src.matching import bucket_spines
from src.recognition import RecognisedSpine


def _spine(
    raw_title: str,
    *,
    tmdb_id: int | None,
    canonical_title: str | None = None,
    release_year: int | None = None,
    format_guess: str | None = None,
    confidence: str = "high",
) -> dict:
    return {
        "spine": RecognisedSpine(
            raw_title=raw_title,
            year=release_year,
            format_guess=format_guess,  # type: ignore[arg-type]
            confidence=confidence,  # type: ignore[arg-type]
        ),
        "tmdb_id": tmdb_id,
        "canonical_title": canonical_title,
        "release_year": release_year,
    }


def test_owned_bluray_match() -> None:
    catalogue = [
        {"tmdb_id": 27205, "format": "bluray", "canonical_title": "Inception", "release_year": 2010}
    ]
    canonicalised = [
        _spine("Inception", tmdb_id=27205, canonical_title="Inception", release_year=2010)
    ]
    result = bucket_spines(canonicalised, catalogue, [])
    assert len(result.owned_bluray) == 1
    assert result.owned_dvd == []
    assert result.not_owned == []
    assert result.unrecognised == []


def test_owned_dvd_only_match() -> None:
    catalogue = [
        {"tmdb_id": 680, "format": "dvd", "canonical_title": "Pulp Fiction", "release_year": 1994}
    ]
    canonicalised = [
        _spine("Pulp Fiction", tmdb_id=680, canonical_title="Pulp Fiction", release_year=1994)
    ]
    result = bucket_spines(canonicalised, catalogue, [])
    assert len(result.owned_dvd) == 1
    assert result.owned_bluray == []


def test_no_match_lands_in_not_owned() -> None:
    canonicalised = [
        _spine("Some Film", tmdb_id=999, canonical_title="Some Film", release_year=2020)
    ]
    result = bucket_spines(canonicalised, [], [])
    assert len(result.not_owned) == 1
    assert result.not_owned[0].tmdb_id == 999


def test_low_confidence_unmatched_lands_in_not_owned() -> None:
    # Under the relaxed design, every spine the model returned a title for is
    # surfaced in a bucket. "unrecognised" is reserved for the rare case where
    # neither title nor tmdb_id is known.
    canonicalised = [_spine("Mystery Spine", tmdb_id=None, confidence="low")]
    result = bucket_spines(canonicalised, [], [])
    assert len(result.not_owned) == 1
    assert result.not_owned[0].raw_title == "Mystery Spine"
    assert result.unrecognised == []


def test_wanted_flag_set_when_not_owned() -> None:
    wanted = [{"tmdb_id": 155, "canonical_title": "The Dark Knight", "release_year": 2008}]
    canonicalised = [
        _spine("The Dark Knight", tmdb_id=155, canonical_title="The Dark Knight", release_year=2008)
    ]
    result = bucket_spines(canonicalised, [], wanted)
    assert len(result.not_owned) == 1
    assert result.not_owned[0].wanted is True


def test_wanted_flag_false_when_owned() -> None:
    catalogue = [
        {
            "tmdb_id": 155,
            "format": "bluray",
            "canonical_title": "The Dark Knight",
            "release_year": 2008,
        }
    ]
    wanted = [{"tmdb_id": 155, "canonical_title": "The Dark Knight", "release_year": 2008}]
    canonicalised = [
        _spine("The Dark Knight", tmdb_id=155, canonical_title="The Dark Knight", release_year=2008)
    ]
    result = bucket_spines(canonicalised, catalogue, wanted)
    assert len(result.owned_bluray) == 1
    assert result.owned_bluray[0].wanted is False


def test_title_fallback_matches_when_tmdb_id_missing() -> None:
    catalogue = [
        {
            "tmdb_id": None,
            "format": "dvd",
            "canonical_title": "Mad Men Season One",
            "release_year": None,
        }
    ]
    canonicalised = [
        _spine(
            "MAD MEN Season One",
            tmdb_id=None,
            canonical_title="MAD MEN Season One",
        )
    ]
    result = bucket_spines(canonicalised, catalogue, [])
    assert len(result.owned_dvd) == 1
    assert result.unrecognised == []


def test_title_fallback_when_one_side_has_tmdb_id() -> None:
    # Catalogue has tmdb_id, recognised spine doesn't — should still match by title.
    catalogue = [
        {
            "tmdb_id": 27205,
            "format": "bluray",
            "canonical_title": "Inception",
            "release_year": 2010,
        }
    ]
    canonicalised = [
        _spine("Inception", tmdb_id=None, canonical_title="Inception")
    ]
    result = bucket_spines(canonicalised, catalogue, [])
    assert len(result.owned_bluray) == 1


def test_wanted_format_specific_dvd_matches_dvd_only() -> None:
    wanted = [{"tmdb_id": 155, "canonical_title": "The Dark Knight", "release_year": 2008, "format": "dvd"}]
    # Case 1: Scanned DVD matches
    canonicalised_dvd = [
        _spine("The Dark Knight", tmdb_id=155, canonical_title="The Dark Knight", release_year=2008, format_guess="dvd")
    ]
    result_dvd = bucket_spines(canonicalised_dvd, [], wanted)
    assert len(result_dvd.not_owned) == 1
    assert result_dvd.not_owned[0].wanted is True

    # Case 2: Scanned Blu-ray does NOT match wanted DVD
    canonicalised_br = [
        _spine("The Dark Knight", tmdb_id=155, canonical_title="The Dark Knight", release_year=2008, format_guess="bluray")
    ]
    result_br = bucket_spines(canonicalised_br, [], wanted)
    assert len(result_br.not_owned) == 1
    assert result_br.not_owned[0].wanted is False


def test_wanted_format_specific_bluray_matches_bluray_only() -> None:
    wanted = [{"tmdb_id": 155, "canonical_title": "The Dark Knight", "release_year": 2008, "format": "bluray"}]
    # Case 1: Scanned Blu-ray matches
    canonicalised_br = [
        _spine("The Dark Knight", tmdb_id=155, canonical_title="The Dark Knight", release_year=2008, format_guess="bluray")
    ]
    result_br = bucket_spines(canonicalised_br, [], wanted)
    assert len(result_br.not_owned) == 1
    assert result_br.not_owned[0].wanted is True

    # Case 2: Scanned DVD does NOT match wanted Blu-ray
    canonicalised_dvd = [
        _spine("The Dark Knight", tmdb_id=155, canonical_title="The Dark Knight", release_year=2008, format_guess="dvd")
    ]
    result_dvd = bucket_spines(canonicalised_dvd, [], wanted)
    assert len(result_dvd.not_owned) == 1
    assert result_dvd.not_owned[0].wanted is False


def test_wanted_format_agnostic_matches_any() -> None:
    wanted = [{"tmdb_id": 155, "canonical_title": "The Dark Knight", "release_year": 2008, "format": None}]
    # Scanned DVD matches format-agnostic
    canonicalised_dvd = [
        _spine("The Dark Knight", tmdb_id=155, canonical_title="The Dark Knight", release_year=2008, format_guess="dvd")
    ]
    result_dvd = bucket_spines(canonicalised_dvd, [], wanted)
    assert len(result_dvd.not_owned) == 1
    assert result_dvd.not_owned[0].wanted is True

    # Scanned Blu-ray matches format-agnostic
    canonicalised_br = [
        _spine("The Dark Knight", tmdb_id=155, canonical_title="The Dark Knight", release_year=2008, format_guess="bluray")
    ]
    result_br = bucket_spines(canonicalised_br, [], wanted)
    assert len(result_br.not_owned) == 1
    assert result_br.not_owned[0].wanted is True
