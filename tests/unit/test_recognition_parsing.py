"""Tests for src.recognition parsing of Gemini structured output."""

from __future__ import annotations

import json
from typing import Any

import pytest

from src import recognition


class _FakeUsage:
    prompt_token_count = 100
    thoughts_token_count = 50
    candidates_token_count = 200
    total_token_count = 350


class _FakeResponse:
    def __init__(self, text: str, usage: _FakeUsage | None = None) -> None:
        self.text = text
        self.usage_metadata = usage


def _install_fake_generate(
    monkeypatch: pytest.MonkeyPatch, fake: Any
) -> None:
    """Patch the Gemini SDK boundary used by recognition.call_gemini."""

    class _FakeModels:
        def generate_content(self, **kwargs: Any) -> Any:
            return fake(**kwargs)

    class _FakeClient:
        def __init__(self, *_: Any, **__: Any) -> None:
            self.models = _FakeModels()

    monkeypatch.setattr(recognition.genai, "Client", _FakeClient)


@pytest.mark.asyncio
async def test_well_formed_response_parsed(monkeypatch: pytest.MonkeyPatch) -> None:
    payload = json.dumps(
        [
            {
                "title": "Inception",
                "year": 2010,
                "format": "Blu-ray",
                "confidence": "high",
            },
            {
                "title": "Pulp Fiction",
                "year": None,
                "format": "DVD",
                "confidence": "medium",
            },
        ]
    )
    _install_fake_generate(
        monkeypatch, lambda **_: _FakeResponse(payload, usage=_FakeUsage())
    )
    spines = await recognition.call_gemini(b"\xff\xd8\xff\xe0fake-bytes", "gemini-3-flash-preview")
    assert len(spines) == 2
    assert spines[0].raw_title == "Inception"
    assert spines[0].year == 2010
    assert spines[0].format_guess == "bluray"
    assert spines[0].confidence == "high"
    assert spines[1].raw_title == "Pulp Fiction"
    assert spines[1].year is None
    assert spines[1].format_guess == "dvd"
    assert spines[1].confidence == "medium"


@pytest.mark.asyncio
async def test_malformed_response_raises_typed_error(monkeypatch: pytest.MonkeyPatch) -> None:
    _install_fake_generate(monkeypatch, lambda **_: _FakeResponse("not-valid-json"))
    with pytest.raises(recognition.RecognitionParseError):
        await recognition.call_gemini(b"x", "gemini-3-flash-preview")


@pytest.mark.asyncio
async def test_empty_response_returns_empty_list(monkeypatch: pytest.MonkeyPatch) -> None:
    _install_fake_generate(monkeypatch, lambda **_: _FakeResponse("[]"))
    spines = await recognition.call_gemini(b"x", "gemini-3-flash-preview")
    assert spines == []


@pytest.mark.asyncio
async def test_low_confidence_preserved(monkeypatch: pytest.MonkeyPatch) -> None:
    payload = json.dumps(
        [{"title": "Frag?", "year": None, "format": "unknown", "confidence": "low"}]
    )
    _install_fake_generate(monkeypatch, lambda **_: _FakeResponse(payload))
    spines = await recognition.call_gemini(b"x", "gemini-3-flash-preview")
    assert len(spines) == 1
    assert spines[0].confidence == "low"


@pytest.mark.asyncio
async def test_format_mapping(monkeypatch: pytest.MonkeyPatch) -> None:
    payload = json.dumps(
        [
            {"title": "A", "year": None, "format": "Blu-ray", "confidence": "high"},
            {"title": "B", "year": None, "format": "DVD", "confidence": "high"},
            {"title": "C", "year": None, "format": "unknown", "confidence": "high"},
        ]
    )
    _install_fake_generate(monkeypatch, lambda **_: _FakeResponse(payload))
    spines = await recognition.call_gemini(b"x", "gemini-3-flash-preview")
    assert spines[0].format_guess == "bluray"
    assert spines[1].format_guess == "dvd"
    assert spines[2].format_guess is None


@pytest.mark.asyncio
async def test_year_preserved_or_none(monkeypatch: pytest.MonkeyPatch) -> None:
    payload = json.dumps(
        [
            {"title": "A", "year": 1999, "format": "DVD", "confidence": "high"},
            {"title": "B", "year": None, "format": "DVD", "confidence": "high"},
        ]
    )
    _install_fake_generate(monkeypatch, lambda **_: _FakeResponse(payload))
    spines = await recognition.call_gemini(b"x", "gemini-3-flash-preview")
    assert spines[0].year == 1999
    assert spines[1].year is None


@pytest.mark.asyncio
async def test_compilation_pack_title_returned_as_is(monkeypatch: pytest.MonkeyPatch) -> None:
    payload = json.dumps(
        [
            {
                "title": "Zero Dark Thirty / Lone Survivor / Green Zone",
                "year": None,
                "format": "Blu-ray",
                "confidence": "high",
            }
        ]
    )
    _install_fake_generate(monkeypatch, lambda **_: _FakeResponse(payload))
    spines = await recognition.call_gemini(b"x", "gemini-3-flash-preview")
    assert spines[0].raw_title == "Zero Dark Thirty / Lone Survivor / Green Zone"
    assert spines[0].format_guess == "bluray"
