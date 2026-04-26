"""Gemini 3 multimodal spine recognition.

The prompt + JSON response schema below MUST stay in lockstep with the
feasibility spike at `spike/test_recognition.py`. That script is the source of
truth (research §R2). Only edit the prompt by deliberate prompt revision.

The Gemini SDK exposes a sync client; we wrap it in a thread executor so the
FastAPI handler can `await` without blocking the event loop.
"""

from __future__ import annotations

import asyncio
import json
import logging
from typing import Any, Literal

from google import genai
from google.genai import types
from pydantic import BaseModel

from src.settings import get_settings

log = logging.getLogger(__name__)


PROMPT = """\
You are looking at a photograph of a shelf containing DVD and/or Blu-ray cases,
viewed spine-on (the narrow side with the title printed vertically).

Extract every distinguishable disc case visible in the image. For each one,
return:
- title: the film or series title as printed on the spine. Use the exact
  title; do not expand abbreviations or guess editions. Include every
  qualifier printed on the spine — season / series / volume / part / disc /
  collection numbers, and any subtitle (e.g. "Mad Men Season Five",
  "Battlestar Galactica Season 2.0", "The Hobbit: An Unexpected Journey").
  Do not silently drop trailing detail.
- year: release year if visibly printed on the spine, otherwise null. Do not
  infer the year from your own knowledge — only report it if you can read it.
- format: "Blu-ray" if the case shows the blue top stripe characteristic of
  Blu-ray packaging, text reading "Blu-ray Disc", or any "4K", "4K UHD",
  "4K Ultra HD" or "Ultra HD" marking (4K discs are always Blu-ray, never
  DVD); "DVD" if it is clearly a standard DVD case; "unknown" if you cannot
  tell.
- confidence: "high" if you can clearly read the full title; "medium" if the
  title is partly obscured or you are inferring missing characters; "low" if
  you can only read a fragment.

Critical rules:
- Do NOT invent titles. If you cannot read the spine, omit it rather than
  guessing a plausible film. False positives are worse than false negatives.
- Do not deduplicate. List every visible case, even if two adjacent cases look
  like the same film.
- Ignore CDs, books, ornaments, or any non-disc items on the shelf.
- Box sets: if the spine carries a single box-set name (e.g. "The Bourne
  Trilogy"), return that name as a single entry. If the spine instead lists
  multiple individual film titles (a compilation pack), return them as a
  single entry with the titles joined by " / " — for example
  "Zero Dark Thirty / Lone Survivor / Green Zone".
- Do not include format markings (DVD, Blu-ray, 4K, UHD, etc.) in the title,
  those go in the format field.

Return a JSON array. Empty array if no cases are visible.
"""


# justified: Gemini schema dict is heterogeneous JSON, no reasonable narrower type.
RESPONSE_SCHEMA: dict[str, Any] = {
    "type": "ARRAY",
    "items": {
        "type": "OBJECT",
        "properties": {
            "title": {"type": "STRING"},
            "year": {"type": "INTEGER", "nullable": True},
            "format": {
                "type": "STRING",
                "enum": ["Blu-ray", "DVD", "unknown"],
            },
            "confidence": {
                "type": "STRING",
                "enum": ["high", "medium", "low"],
            },
        },
        "required": ["title", "format", "confidence"],
    },
}


_FORMAT_MAP: dict[str, Literal["bluray", "dvd"] | None] = {
    "Blu-ray": "bluray",
    "DVD": "dvd",
    "unknown": None,
}


class RecognitionParseError(Exception):
    """Raised when Gemini returns text that cannot be parsed as the schema."""


class RecognitionCallError(Exception):
    """Raised when the Gemini transport layer fails."""


class RecognisedSpine(BaseModel):
    raw_title: str
    year: int | None
    format_guess: Literal["bluray", "dvd"] | None
    confidence: Literal["high", "medium", "low"]


def _parse_items(text: str | None) -> list[RecognisedSpine]:
    if text is None:
        raise RecognitionParseError("empty response text")
    try:
        items = json.loads(text)
    except json.JSONDecodeError as exc:
        raise RecognitionParseError(f"invalid JSON: {exc}") from exc
    if not isinstance(items, list):
        raise RecognitionParseError("expected JSON array")

    spines: list[RecognisedSpine] = []
    for raw in items:
        if not isinstance(raw, dict):
            raise RecognitionParseError("array element is not an object")
        title = raw.get("title")
        fmt = raw.get("format")
        confidence = raw.get("confidence")
        year = raw.get("year")
        if not isinstance(title, str) or not title:
            raise RecognitionParseError("missing or empty title")
        if fmt not in _FORMAT_MAP:
            raise RecognitionParseError(f"unrecognised format value: {fmt!r}")
        if confidence not in ("high", "medium", "low"):
            raise RecognitionParseError(f"unrecognised confidence: {confidence!r}")
        if year is not None and not isinstance(year, int):
            raise RecognitionParseError(f"year must be int or null: {year!r}")
        spines.append(
            RecognisedSpine(
                raw_title=title,
                year=year,
                format_guess=_FORMAT_MAP[fmt],
                confidence=confidence,
            )
        )
    return spines


def _build_config() -> types.GenerateContentConfig:
    return types.GenerateContentConfig(
        response_mime_type="application/json",
        response_schema=RESPONSE_SCHEMA,
        thinking_config=types.ThinkingConfig(thinking_budget=512),
        media_resolution=types.MediaResolution.MEDIA_RESOLUTION_HIGH,
    )


def _generate(
    image_bytes: bytes, model_name: str
) -> tuple[str | None, Any]:  # justified: usage_metadata is SDK-typed but we only getattr.
    settings = get_settings()
    client = genai.Client(api_key=settings.gemini_api_key)
    image_part = types.Part.from_bytes(data=image_bytes, mime_type="image/jpeg")
    response = client.models.generate_content(
        model=model_name,
        contents=[image_part, PROMPT],
        config=_build_config(),
    )
    return response.text, getattr(response, "usage_metadata", None)


async def call_gemini(image_bytes: bytes, model_name: str) -> list[RecognisedSpine]:
    """Send a photo to Gemini and return parsed RecognisedSpine entries."""
    log.info(
        "recognition.call_gemini photo_bytes=%d model=%s", len(image_bytes), model_name
    )
    try:
        text, usage = await asyncio.to_thread(_generate, image_bytes, model_name)
    except RecognitionParseError:
        raise
    except Exception as exc:
        log.warning("recognition.call_gemini transport error: %s", exc)
        raise RecognitionCallError(f"gemini transport: {exc}") from exc

    spines = _parse_items(text)

    log.info(
        "recognition.call_gemini status=ok spines=%d "
        "prompt_tokens=%s thinking_tokens=%s output_tokens=%s",
        len(spines),
        getattr(usage, "prompt_token_count", None),
        getattr(usage, "thoughts_token_count", None),
        getattr(usage, "candidates_token_count", None),
    )
    return spines
