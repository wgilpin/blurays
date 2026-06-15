"""add format to wanted entries

Revision ID: 0003_wanted_format
Revises: 0002_optional_canonicalisation
Create Date: 2026-06-15
"""

import sqlalchemy as sa
from alembic import op

revision = "0003_wanted_format"
down_revision = "0002_optional_canonicalisation"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("wanted_entries", sa.Column("format", sa.Text(), nullable=True))
    op.create_check_constraint(
        "ck_wanted_format",
        "wanted_entries",
        "format IN ('dvd','bluray')",
    )


def downgrade() -> None:
    op.drop_constraint("ck_wanted_format", "wanted_entries", type_="check")
    op.drop_column("wanted_entries", "format")
