"""
Step 3. Build data/analysis.duckdb from the downloaded Parquet files.

Runs queries/prepare/*.sql in order. The database is rebuilt from scratch on every run,
so the result does not depend on previous runs. The texts are stored unchanged.

    uv run scripts/prepare_data.py
"""

import os
import sys

import duckdb

from common import DATABASE_PATH, QUERIES_DIR, ROOT, raw_path


def main():
    for split in ("train", "test"):
        if not (ROOT / raw_path(split)).exists():
            sys.exit(f"[FALLO] Falta {raw_path(split)}: ejecuta antes scripts/download_data.py")
    os.chdir(ROOT)  # the SQL uses paths relative to the repository root
    DATABASE_PATH.unlink(missing_ok=True)
    with duckdb.connect(str(DATABASE_PATH)) as connection:
        for sql_file in sorted((QUERIES_DIR / "prepare").glob("*.sql")):
            connection.execute(sql_file.read_text(encoding="utf-8"))
            print(f"[ OK  ] prepare/{sql_file.name}")
        for (table,) in connection.sql("SELECT table_name FROM information_schema.tables ORDER BY 1").fetchall():
            rows = connection.sql(f"SELECT count(*) FROM {table}").fetchall()[0][0]
            print(f"        {table}: {rows:,} filas".replace(",", "."))
    print(f"[ OK  ] {DATABASE_PATH.relative_to(ROOT).as_posix()} ({DATABASE_PATH.stat().st_size / 1e6:.0f} MB)")


if __name__ == "__main__":
    main()
