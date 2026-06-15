"""SQLAlchemy ORM models matching specs/001-blu-ray-dedup-app/data-model.md."""

from datetime import datetime
from uuid import UUID, uuid4

from sqlalchemy import CheckConstraint, DateTime, Integer, String, UniqueConstraint, func
from sqlalchemy.dialects.postgresql import UUID as PG_UUID
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column


class Base(DeclarativeBase):
    pass


class CatalogueEntry(Base):
    __tablename__ = "catalogue_entries"
    __table_args__ = (
        UniqueConstraint("tmdb_id", "format", name="uq_catalogue_tmdb_format"),
        CheckConstraint("format IN ('dvd','bluray')", name="ck_catalogue_format"),
        CheckConstraint(
            "source_confidence IN ('high','medium','low')",
            name="ck_catalogue_confidence",
        ),
    )

    id: Mapped[UUID] = mapped_column(PG_UUID(as_uuid=True), primary_key=True, default=uuid4)
    tmdb_id: Mapped[int | None] = mapped_column(Integer, nullable=True)
    canonical_title: Mapped[str] = mapped_column(String, nullable=False)
    release_year: Mapped[int | None] = mapped_column(Integer, nullable=True)
    format: Mapped[str] = mapped_column(String, nullable=False)
    source_confidence: Mapped[str] = mapped_column(String, nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )


class WantedEntry(Base):
    __tablename__ = "wanted_entries"
    __table_args__ = (
        UniqueConstraint("tmdb_id", name="uq_wanted_tmdb"),
        CheckConstraint("format IN ('dvd','bluray')", name="ck_wanted_format"),
    )

    id: Mapped[UUID] = mapped_column(PG_UUID(as_uuid=True), primary_key=True, default=uuid4)
    tmdb_id: Mapped[int] = mapped_column(Integer, nullable=False)
    canonical_title: Mapped[str] = mapped_column(String, nullable=False)
    release_year: Mapped[int] = mapped_column(Integer, nullable=False)
    format: Mapped[str | None] = mapped_column(String, nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )


class RecognitionAuditLog(Base):
    __tablename__ = "recognition_audit_log"
    __table_args__ = (
        CheckConstraint("purpose IN ('seed','shop_check')", name="ck_audit_purpose"),
    )

    id: Mapped[UUID] = mapped_column(PG_UUID(as_uuid=True), primary_key=True, default=uuid4)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )
    purpose: Mapped[str] = mapped_column(String, nullable=False)
    photo_bytes: Mapped[int] = mapped_column(Integer, nullable=False)
    model_name: Mapped[str] = mapped_column(String, nullable=False)
    gemini_status: Mapped[str] = mapped_column(String, nullable=False)
    spines_returned: Mapped[int] = mapped_column(Integer, nullable=False)
    tmdb_lookups: Mapped[int] = mapped_column(Integer, nullable=False)
    duration_ms: Mapped[int] = mapped_column(Integer, nullable=False)
