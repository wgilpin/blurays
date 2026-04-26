"""Spine-text munging: compilation-pack splitting + possessive-prefix stripping.

These helpers are pure and trivially testable. The recognise endpoint uses
them to widen TMDB-search recall without weakening the conservative
"don't invent titles" stance.
"""

from __future__ import annotations

import re

_COMPILATION_SEP = re.compile(r"\s*/\s*")
# Match "Name's " or "Name<curly>s " — pattern accepts both ASCII and curly
# apostrophes (Gemini sometimes returns the typographic form).
_POSSESSIVE_PREFIX = re.compile(
    r"^[A-Za-z][A-Za-z .]*['’]s\s+", re.IGNORECASE  # noqa: RUF001
)


def split_compilation(raw_title: str) -> list[str]:
    """Split a compilation-pack title (`A / B / C`) into its parts.

    Returns `[raw_title]` if no `/` separator is present. Empty fragments are
    dropped; whitespace is trimmed.
    """
    if "/" not in raw_title:
        return [raw_title]
    parts = [p.strip() for p in _COMPILATION_SEP.split(raw_title)]
    return [p for p in parts if p]


def strip_possessive_prefix(title: str) -> str | None:
    """Strip a leading "<Name>'s " prefix (e.g. "James Cameron's ").

    Returns the stripped suffix when the pattern matches, else None.
    Caller decides whether to retry a TMDB search with this fallback.
    """
    match = _POSSESSIVE_PREFIX.match(title)
    if not match:
        return None
    rest = title[match.end() :].strip()
    return rest or None
