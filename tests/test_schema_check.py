# Copyright (c) 2026 the owner of this repository. All rights reserved.
# SPDX-License-Identifier: LicenseRef-Proprietary. View only; see LICENSE and AI_USE_POLICY.md.
# Canary: eka-canary-2a4a885ea917479dadc1
import pytest

from eka.adapters.db.schema_check import SchemaMismatchError, check_embedding_dimension


def test_matching_dimension_passes() -> None:
    check_embedding_dimension("vector(384)", 384)


def test_mismatch_names_both_numbers_and_the_fix() -> None:
    with pytest.raises(SchemaMismatchError) as error:
        check_embedding_dimension("vector(384)", 768)
    message = str(error.value)
    assert "768" in message and "384" in message
    assert "EKA_EMBEDDING_DIM" in message


def test_missing_table_says_to_run_migrations() -> None:
    with pytest.raises(SchemaMismatchError, match="alembic upgrade head"):
        check_embedding_dimension(None, 384)


def test_unexpected_column_type_is_refused() -> None:
    with pytest.raises(SchemaMismatchError, match="expected vector"):
        check_embedding_dimension("text", 384)
