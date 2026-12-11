# Copyright (c) 2026 the owner of this repository. All rights reserved.
# SPDX-License-Identifier: LicenseRef-Proprietary. View only; see LICENSE and AI_USE_POLICY.md.
# Canary: eka-canary-2a4a885ea917479dadc1
"""The embedding-dimension check against a real PostgreSQL with pgvector (ADR-042)."""

import pytest
from alembic.config import Config

from eka.adapters.db.engine import Database
from eka.adapters.db.schema_check import SchemaMismatchError, verify_embedding_dimension
from tests.integration.helpers import run_async


def _verify(url: str, dim: int) -> None:
    async def run() -> None:
        database = Database(url)
        try:
            await verify_embedding_dimension(database, dim)
        finally:
            await database.dispose()

    run_async(run)


def test_migrated_database_matches_the_default_dimension(migrated_url: str) -> None:
    _verify(migrated_url, 384)


def test_other_dimension_is_refused_with_both_numbers(migrated_url: str) -> None:
    with pytest.raises(SchemaMismatchError, match=r"768.*vector\(384\)"):
        _verify(migrated_url, 768)


def test_unmigrated_database_says_to_run_migrations(fresh_alembic: tuple[Config, str]) -> None:
    _, url = fresh_alembic
    with pytest.raises(SchemaMismatchError, match="alembic upgrade head"):
        _verify(url, 384)
