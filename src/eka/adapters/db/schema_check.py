# Copyright (c) 2026 the owner of this repository. All rights reserved.
# SPDX-License-Identifier: LicenseRef-Proprietary. View only; see LICENSE and AI_USE_POLICY.md.
# Canary: eka-canary-2a4a885ea917479dadc1
"""Startup check that the configured embedding model fits the ``chunks.embedding`` column (ADR-042).

A model with another dimension would otherwise fail on the first insert or search, long after
startup. One catalog query reads the column type (``vector(384)``) and compares the number.
"""

import logging
import re

from sqlalchemy import text
from sqlalchemy.exc import OperationalError

from eka.adapters.db.engine import Database

logger = logging.getLogger(__name__)
_COLUMN_TYPE_SQL = text(
    "SELECT format_type(atttypid, atttypmod) FROM pg_attribute "
    "WHERE attrelid = to_regclass('chunks') AND attname = 'embedding' AND NOT attisdropped"
)
_VECTOR_TYPE = re.compile(r"^vector\((\d+)\)$")


class SchemaMismatchError(RuntimeError):
    """The database schema does not match what this build expects; the service must not start."""


def check_embedding_dimension(column_type: str | None, configured: int) -> None:
    """Pure comparison of the column type reported by PostgreSQL with the configured dimension."""
    if column_type is None:
        raise SchemaMismatchError(
            "Table chunks (column embedding) does not exist: the database migrations have not "
            "been run. Run `alembic upgrade head` (Compose: the `migrate` service) and start again."
        )
    match = _VECTOR_TYPE.match(column_type)
    if match is None:
        raise SchemaMismatchError(
            f"chunks.embedding has type '{column_type}', expected vector(N). Check the migrations."
        )
    stored = int(match.group(1))
    if stored != configured:
        raise SchemaMismatchError(
            f"Embedding dimension mismatch: EKA_EMBEDDING_DIM is {configured} but the database "
            f"column chunks.embedding is vector({stored}). Set EKA_EMBEDDING_DIM={stored} with a "
            f"model that produces {stored} dimensions, or add a migration and re-embed to "
            f"{configured}."
        )


async def verify_embedding_dimension(database: Database, configured: int) -> None:
    """One query against the catalog; raises SchemaMismatchError instead of starting.

    An unreachable database is not a schema problem: the service still starts and ``/health/ready``
    reports 503 until the database answers (existing behaviour), so only a warning is logged.
    """
    try:
        async with database.engine.connect() as connection:
            column_type = (await connection.execute(_COLUMN_TYPE_SQL)).scalar_one_or_none()
    except OperationalError:
        logger.warning("schema check skipped: database not reachable at startup")
        return
    check_embedding_dimension(column_type, configured)
