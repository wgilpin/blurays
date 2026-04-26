"""SQLAlchemy engine + session factory + FastAPI dependency."""

import logging
from collections.abc import Iterator

from sqlalchemy import create_engine
from sqlalchemy.engine import Engine
from sqlalchemy.orm import Session, sessionmaker

from src.settings import get_settings

log = logging.getLogger(__name__)


def _build_engine() -> Engine:
    return create_engine(
        get_settings().database_url,
        pool_pre_ping=True,
        future=True,
    )


engine: Engine = _build_engine()
SessionLocal: sessionmaker[Session] = sessionmaker(
    bind=engine,
    autoflush=False,
    autocommit=False,
    expire_on_commit=False,
    future=True,
)


def get_session() -> Iterator[Session]:
    """FastAPI dependency: yields a session and ensures rollback on error."""
    session = SessionLocal()
    try:
        yield session
    except Exception:
        # justified: rollback any failed unit-of-work before re-raise; caller
        # (FastAPI exception handler) does the actual logging with route context.
        log.warning("get_session: rolling back on exception", exc_info=True)
        session.rollback()
        raise
    finally:
        session.close()
