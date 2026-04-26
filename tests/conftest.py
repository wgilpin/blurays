"""Shared pytest fixtures.

DB fixtures bind to TEST_DATABASE_URL (Constitution VII — never the live DB).
Recognition + TMDB fixtures monkeypatch the module boundaries (Constitution I).
"""

from __future__ import annotations

import os
from collections.abc import Iterator
from typing import Any

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine
from sqlalchemy.exc import OperationalError
from sqlalchemy.orm import Session, sessionmaker


def _test_db_url() -> str:
    return os.environ["TEST_DATABASE_URL"]


def _db_reachable(url: str) -> bool:
    try:
        eng = create_engine(url)
        with eng.connect() as c:
            c.execute(text("SELECT 1"))
        eng.dispose()
        return True
    except OperationalError:
        return False


@pytest.fixture(scope="session")
def db_engine() -> Iterator[Engine]:
    url = _test_db_url()
    if not _db_reachable(url):
        pytest.skip(f"Test DB not reachable at {url}")

    from src.models_db import Base

    eng = create_engine(url, future=True)
    Base.metadata.drop_all(eng)
    Base.metadata.create_all(eng)
    yield eng
    eng.dispose()


@pytest.fixture
def db_session(db_engine: Engine) -> Iterator[Session]:
    """Per-test session that rolls back at teardown."""
    connection = db_engine.connect()
    transaction = connection.begin()
    factory = sessionmaker(bind=connection, autoflush=False, expire_on_commit=False)
    session = factory()
    try:
        yield session
    finally:
        session.close()
        transaction.rollback()
        connection.close()


@pytest.fixture
def client(db_session: Session) -> Iterator[TestClient]:
    """FastAPI TestClient with get_session overridden to the per-test session."""
    from src.db import get_session
    from src.main import create_app

    app = create_app()

    def _override() -> Iterator[Session]:
        yield db_session

    app.dependency_overrides[get_session] = _override
    with TestClient(app) as c:
        yield c
    app.dependency_overrides.clear()


@pytest.fixture
def mock_gemini(monkeypatch: pytest.MonkeyPatch) -> dict[str, Any]:
    """Replace src.recognition.call_gemini with a controllable double."""
    state: dict[str, Any] = {"return_value": [], "raise": None, "calls": []}

    async def fake_call_gemini(image_bytes: bytes, model_name: str) -> list[Any]:
        state["calls"].append({"bytes": len(image_bytes), "model": model_name})
        if state["raise"] is not None:
            raise state["raise"]
        return state["return_value"]

    import src.recognition as recognition

    monkeypatch.setattr(recognition, "call_gemini", fake_call_gemini)
    return state


@pytest.fixture
def mock_tmdb(monkeypatch: pytest.MonkeyPatch) -> dict[str, Any]:
    """Replace src.tmdb.search_movie with a controllable double."""
    state: dict[str, Any] = {"results": {}, "default": None, "calls": []}

    async def fake_search_movie(query: str, year: int | None) -> Any:
        state["calls"].append({"query": query, "year": year})
        key = (query, year)
        if key in state["results"]:
            return state["results"][key]
        if query in state["results"]:
            return state["results"][query]
        return state["default"]

    import src.tmdb as tmdb

    monkeypatch.setattr(tmdb, "search_movie", fake_search_movie)
    return state
