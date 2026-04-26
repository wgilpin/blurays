"""relax canonicalisation: tmdb_id and release_year become optional

Revision ID: 0002_optional_canonicalisation
Revises: 0001_initial
Create Date: 2026-04-26
"""

import sqlalchemy as sa
from alembic import op

revision = "0002_optional_canonicalisation"
down_revision = "0001_initial"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.alter_column(
        "catalogue_entries",
        "tmdb_id",
        existing_type=sa.Integer(),
        nullable=True,
    )
    op.alter_column(
        "catalogue_entries",
        "release_year",
        existing_type=sa.Integer(),
        nullable=True,
    )


def downgrade() -> None:
    op.alter_column(
        "catalogue_entries",
        "release_year",
        existing_type=sa.Integer(),
        nullable=False,
    )
    op.alter_column(
        "catalogue_entries",
        "tmdb_id",
        existing_type=sa.Integer(),
        nullable=False,
    )
