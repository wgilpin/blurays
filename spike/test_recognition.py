"""
Spike: spine recognition accuracy test for the Blu-ray/DVD dedup app.

Usage:
    export GEMINI_API_KEY=...
    uv run python test_recognition.py path/to/shelf1.jpg path/to/shelf2.jpg ...

For each image:
- Sends to Gemini 3 Flash Preview with structured output.
- Prints extracted titles for manual eval.
- Writes raw JSON response next to the image as <image>.result.json.
"""

import argparse
import json
import mimetypes
import os
import sys
import time
from pathlib import Path

from google import genai
from google.genai import types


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


RESPONSE_SCHEMA = {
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


def analyse_image(client: genai.Client, image_path: Path) -> dict:
    mime_type, _ = mimetypes.guess_type(image_path)
    if mime_type is None:
        mime_type = "image/jpeg"

    image_bytes = image_path.read_bytes()

    image_part = types.Part.from_bytes(data=image_bytes, mime_type=mime_type)

    config = types.GenerateContentConfig(
        response_mime_type="application/json",
        response_schema=RESPONSE_SCHEMA,
        thinking_config=types.ThinkingConfig(thinking_budget=512),
        media_resolution="MEDIA_RESOLUTION_HIGH",
    )

    started = time.monotonic()
    response = client.models.generate_content(
        model="gemini-3-flash-preview",
        contents=[image_part, PROMPT],
        config=config,
    )
    elapsed = time.monotonic() - started

    try:
        items = json.loads(response.text)
    except (json.JSONDecodeError, TypeError):
        items = None

    usage = getattr(response, "usage_metadata", None)
    return {
        "image": str(image_path),
        "elapsed_seconds": round(elapsed, 2),
        "items": items,
        "raw_text": response.text,
        "usage": {
            "prompt_tokens": getattr(usage, "prompt_token_count", None),
            "thinking_tokens": getattr(usage, "thoughts_token_count", None),
            "output_tokens": getattr(usage, "candidates_token_count", None),
            "total_tokens": getattr(usage, "total_token_count", None),
        }
        if usage
        else None,
    }


def print_result(result: dict) -> None:
    print(f"\n=== {result['image']} ===")
    print(f"Latency: {result['elapsed_seconds']}s")
    if result["usage"]:
        u = result["usage"]
        print(
            f"Tokens: prompt={u['prompt_tokens']} "
            f"think={u['thinking_tokens']} out={u['output_tokens']}"
        )

    items = result["items"]
    if items is None:
        print("MODEL DID NOT RETURN VALID JSON. Raw text:")
        print(result["raw_text"])
        return

    if not items:
        print("No cases detected.")
        return

    print(f"{len(items)} case(s) detected:")
    for i, item in enumerate(items, 1):
        year = item.get("year")
        year_str = f" ({year})" if year else ""
        fmt = item.get("format", "?")
        conf = item.get("confidence", "?")
        title = item.get("title", "<no title>")
        print(f"  {i:2d}. [{conf:6s}] [{fmt:7s}] {title}{year_str}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("images", nargs="+", type=Path, help="Image file paths")
    args = parser.parse_args()

    api_key = os.environ.get("GEMINI_API_KEY") or os.environ.get(
        "GOOGLE_API_KEY"
    )
    if not api_key:
        print(
            "ERROR: set GEMINI_API_KEY (or GOOGLE_API_KEY) in your environment.",
            file=sys.stderr,
        )
        return 2

    missing = [p for p in args.images if not p.is_file()]
    if missing:
        for p in missing:
            print(f"ERROR: not a file: {p}", file=sys.stderr)
        return 2

    client = genai.Client(api_key=api_key)

    summary = []
    for image_path in args.images:
        try:
            result = analyse_image(client, image_path)
        except Exception as exc:  # noqa: BLE001 — spike script
            print(f"\n=== {image_path} ===")
            print(f"FAILED: {exc!r}")
            summary.append({"image": str(image_path), "error": repr(exc)})
            continue

        print_result(result)

        out_path = image_path.with_suffix(image_path.suffix + ".result.json")
        out_path.write_text(json.dumps(result, indent=2))
        summary.append(
            {
                "image": str(image_path),
                "count": len(result["items"]) if result["items"] else 0,
                "elapsed_seconds": result["elapsed_seconds"],
            }
        )

    print("\n=== Summary ===")
    for s in summary:
        print(json.dumps(s))

    return 0


if __name__ == "__main__":
    sys.exit(main())
