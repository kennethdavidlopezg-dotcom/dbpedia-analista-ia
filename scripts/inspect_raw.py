"""
Step 2. Inspect the downloaded Parquet files BEFORE any preparation.

Runs queries/inspect/*.sql in an in-memory DuckDB that reads the Parquet files directly,
so these figures are the "before" reference that checks/c01 compares with the prepared tables.

    uv run scripts/inspect_raw.py
"""

import os
import sys

import duckdb

from common import ROOT, raw_path, run_query_dir


def main():
    for split in ("train", "test"):
        if not (ROOT / raw_path(split)).exists():
            sys.exit(f"[FALLO] Falta {raw_path(split)}: ejecuta antes scripts/download_data.py")
    os.chdir(ROOT)  # the SQL uses paths relative to the repository root
    with duckdb.connect() as connection:
        return run_query_dir("inspect", connection)


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
