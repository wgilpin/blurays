"""initial schema: catalogue_entries, wanted_entries, recognition_audit_log

Revision ID: 0001_initial
Revises:
Create Date: 2026-04-26
"""

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = "0001_initial"
down_revision = None
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "catalogue_entries",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("tmdb_id", sa.Integer(), nullable=False),
        sa.Column("canonical_title", sa.Text(), nullable=False),
        sa.Column("release_year", sa.Integer(), nullable=False),
        sa.Column("format", sa.Text(), nullable=False),
        sa.Column("source_confidence", sa.Text(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.UniqueConstraint("tmdb_id", "format", name="uq_catalogue_tmdb_format"),
        sa.CheckConstraint("format IN ('dvd','bluray')", name="ck_catalogue_format"),
        sa.CheckConstraint(
            "source_confidence IN ('high','medium','low')",
            name="ck_catalogue_confidence",
        ),
    )

    op.create_table(
        "wanted_entries",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("tmdb_id", sa.Integer(), nullable=False),
        sa.Column("canonical_title", sa.Text(), nullable=False),
        sa.Column("release_year", sa.Integer(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.UniqueConstraint("tmdb_id", name="uq_wanted_tmdb"),
    )

    op.create_table(
        "recognition_audit_log",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.Column("purpose", sa.Text(), nullable=False),
        sa.Column("photo_bytes", sa.Integer(), nullable=False),
        sa.Column("model_name", sa.Text(), nullable=False),
        sa.Column("gemini_status", sa.Text(), nullable=False),
        sa.Column("spines_returned", sa.Integer(), nullable=False),
        sa.Column("tmdb_lookups", sa.Integer(), nullable=False),
        sa.Column("duration_ms", sa.Integer(), nullable=False),
        sa.CheckConstraint(
            "purpose IN ('seed','shop_check')", name="ck_audit_purpose"
        ),
    )


def downgrade() -> None:
    op.drop_table("recognition_audit_log")
    op.drop_table("wanted_entries")
    op.drop_table("catalogue_entries")
