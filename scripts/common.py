"""Shared paths, settings and the SQL runner used by every script."""

import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT / "data"
RAW_DIR = DATA_DIR / "raw"
DATABASE_PATH = DATA_DIR / "analysis.duckdb"
QUERIES_DIR = ROOT / "queries"
RESULTS_DIR = ROOT / "results"

DATASET = "fancyzhx/dbpedia_14"
# Pinned commit of the dataset repository: everyone downloads exactly the same bytes.
DATASET_REVISION = "9abd46cf7fc8b4c64290f26993c540b92aa145ac"
SPLIT_FILES = {
    "train": "dbpedia_14/train-00000-of-00001.parquet",
    "test": "dbpedia_14/test-00000-of-00001.parquet",
}

# Windows consoles default to a code page that breaks on non-ASCII text.
try:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
except Exception:
    pass


def raw_path(split):
    """Local path of the downloaded Parquet file of a split, relative to ROOT (as used in SQL)."""
    return (RAW_DIR / SPLIT_FILES[split]).relative_to(ROOT).as_posix()


def fingerprint(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()[:16]


def query_to_csv(connection, sql_file):
    """Run one .sql file and return (number of rows, result as CSV text)."""
    relation = connection.sql(sql_file.read_text(encoding="utf-8"))
    rows = relation.fetchall()
    lines = [",".join(relation.columns)] + [",".join(csv_cell(value) for value in row) for row in rows]
    return len(rows), "\n".join(lines) + "\n"


def run_query_file(connection, sql_file, out_dir):
    """Run one .sql file, write its result as CSV and return (rows, fingerprint)."""
    rows, csv_text = query_to_csv(connection, sql_file)
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / f"{sql_file.stem}.csv").write_text(csv_text, encoding="utf-8")
    return rows, fingerprint(csv_text)


def csv_cell(value):
    if value is None:
        return ""
    text = str(value)
    if any(ch in text for ch in ',"\n\r'):
        text = '"' + text.replace('"', '""') + '"'
    return text


def write_json(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def run_query_dir(step, connection=None):
    """Run every queries/<step>/*.sql, save results/<step>/<name>.csv and a run log.

    Each query is a single SELECT with a complete ORDER BY, so its CSV is identical on every run.
    Returns the number of failed queries.
    """
    import datetime
    import time

    import duckdb

    sql_files = sorted((QUERIES_DIR / step).glob("*.sql"))
    out_dir = RESULTS_DIR / step
    own_connection = connection is None
    if own_connection:
        if not DATABASE_PATH.exists():
            sys.exit("[FALLO] No existe data/analysis.duckdb: ejecuta antes scripts/prepare_data.py")
        connection = duckdb.connect(str(DATABASE_PATH), read_only=True)
    log = {
        "step": step,
        "executed_at": datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds"),
        "dataset": DATASET,
        "dataset_revision": DATASET_REVISION,
        "duckdb_version": duckdb.__version__,
        "queries": {},
    }
    failures = 0
    for sql_file in sql_files:
        start = time.perf_counter()
        try:
            rows, print_ = run_query_file(connection, sql_file, out_dir)
        except Exception as error:
            print(f"[FALLO] {step}/{sql_file.name}: {str(error).splitlines()[0][:160]}")
            failures += 1
            continue
        seconds = round(time.perf_counter() - start, 1)
        log["queries"][sql_file.stem] = {
            "sql": sql_file.relative_to(ROOT).as_posix(),
            "sql_sha256": fingerprint(sql_file.read_text(encoding="utf-8")),
            "result": f"results/{step}/{sql_file.stem}.csv",
            "rows": rows,
            "fingerprint": print_,
        }
        print(f"[ OK  ] {step}/{sql_file.stem}: {rows} filas ({seconds} s)")
    if own_connection:
        connection.close()
    write_json(out_dir / "run_log.json", log)
    return failures
