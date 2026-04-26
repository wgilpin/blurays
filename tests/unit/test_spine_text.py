"""Tests for src.spine_text."""

from src.spine_text import split_compilation, strip_possessive_prefix


def test_split_compilation_single_title() -> None:
    assert split_compilation("Inception") == ["Inception"]


def test_split_compilation_multiple_parts() -> None:
    assert split_compilation(
        "Zero Dark Thirty / Lone Survivor / Green Zone"
    ) == ["Zero Dark Thirty", "Lone Survivor", "Green Zone"]


def test_split_compilation_handles_irregular_whitespace() -> None:
    assert split_compilation("A/B / C  /D") == ["A", "B", "C", "D"]


def test_split_compilation_drops_empty_fragments() -> None:
    assert split_compilation("A//B") == ["A", "B"]


def test_strip_possessive_prefix_basic() -> None:
    assert strip_possessive_prefix("James Cameron's Avatar") == "Avatar"


def test_strip_possessive_prefix_uppercase() -> None:
    assert strip_possessive_prefix("JAMES CAMERON'S AVATAR") == "AVATAR"


def test_strip_possessive_prefix_curly_apostrophe() -> None:
    assert strip_possessive_prefix("Tim Burton’s Corpse Bride") == "Corpse Bride"  # noqa: RUF001


def test_strip_possessive_prefix_no_match() -> None:
    assert strip_possessive_prefix("Inception") is None


def test_strip_possessive_prefix_only_prefix() -> None:
    # "James Cameron's " with nothing after → reject.
    assert strip_possessive_prefix("James Cameron's ") is None
