"""
Step 7. Export the traceability manifest, or check that the analysis reproduces.

    uv run scripts/export_results.py          # build results/manifest.json
    uv run scripts/export_results.py --check  # re-run every query and compare with the manifest

The manifest links every CSV in results/ to the SQL file that produced it, the subquestion it
answers, the run date, the dataset revision and a SHA-256 fingerprint of its content.
Building it fails if a CSV no longer matches the fingerprint logged when it was generated
(for example, because someone edited it by hand) or if its SQL changed after that run.
"""

import argparse
import json
import os
import re
import sys

import duckdb

from common import (DATABASE_PATH, DATASET, DATASET_REVISION, QUERIES_DIR, RESULTS_DIR, ROOT,
                    fingerprint, query_to_csv, write_json)

STEPS = ("inspect", "explore", "analysis", "checks")
MANIFEST = RESULTS_DIR / "manifest.json"


def subquestion(sql_file):
    match = re.search(r"^-- Subpregunta: (.+)$", sql_file.read_text(encoding="utf-8"), re.MULTILINE)
    return match.group(1).strip() if match else ""


def build_manifest():
    entries, problems = [], 0
    for step in STEPS:
        log_path = RESULTS_DIR / step / "run_log.json"
        if not log_path.exists():
            print(f"[FALLO] Falta {log_path.relative_to(ROOT).as_posix()}: ejecuta antes el paso '{step}'")
            problems += 1
            continue
        log = json.loads(log_path.read_text(encoding="utf-8"))
        for info in log["queries"].values():
            sql_file, csv_file = ROOT / info["sql"], ROOT / info["result"]
            current_csv = fingerprint(csv_file.read_text(encoding="utf-8"))
            current_sql = fingerprint(sql_file.read_text(encoding="utf-8"))
            if current_csv != info["fingerprint"]:
                print(f"[FALLO] {info['result']}: el CSV no coincide con el generado por su consulta")
                problems += 1
            if current_sql != info["sql_sha256"]:
                print(f"[FALLO] {info['sql']}: la consulta cambió después de generar su resultado; vuelve a ejecutar '{step}'")
                problems += 1
            entries.append({
                "result": info["result"], "sql": info["sql"], "subquestion": subquestion(sql_file),
                "rows": info["rows"], "fingerprint": info["fingerprint"], "executed_at": log["executed_at"],
            })
    independent = RESULTS_DIR / "checks" / "independent_checks.csv"
    if independent.exists():
        entries.append({
            "result": "results/checks/independent_checks.csv", "sql": None,
            "producer": "scripts/validate.py (Python + pyarrow, sin DuckDB)", "subquestion": "SQ1-SQ5 (validación)",
            "rows": independent.read_text(encoding="utf-8").count("\n") - 1,
            "fingerprint": fingerprint(independent.read_text(encoding="utf-8")),
        })
    write_json(MANIFEST, {
        "dataset": DATASET, "dataset_revision": DATASET_REVISION, "duckdb_version": duckdb.__version__,
        "database": DATABASE_PATH.relative_to(ROOT).as_posix(), "results": entries,
    })
    print(f"[{' OK  ' if not problems else 'FALLO'}] {MANIFEST.relative_to(ROOT).as_posix()}: {len(entries)} resultados")
    return problems


def check_reproduction():
    if not MANIFEST.exists():
        sys.exit("[FALLO] No existe results/manifest.json")
    expected = {e["result"]: e["fingerprint"] for e in json.loads(MANIFEST.read_text(encoding="utf-8"))["results"] if e["sql"]}
    failures = 0
    os.chdir(ROOT)  # inspect/ and checks/ read the raw Parquet files by relative path
    with duckdb.connect(str(DATABASE_PATH), read_only=True) as connection:
        for step in STEPS:
            for sql_file in sorted((QUERIES_DIR / step).glob("*.sql")):
                result = f"results/{step}/{sql_file.stem}.csv"
                _, csv_text = query_to_csv(connection, sql_file)
                ok = expected.get(result) == fingerprint(csv_text)
                failures += not ok
                print(f"[{' OK  ' if ok else 'FALLO'}] {result}")
    print("\nREPRODUCIBLE" if failures == 0 else f"\nNO REPRODUCIBLE ({failures} resultado/s distintos)")
    return failures


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="re-run every query and compare with the manifest")
    args = parser.parse_args()
    if not DATABASE_PATH.exists():
        sys.exit("[FALLO] No existe data/analysis.duckdb: ejecuta antes scripts/prepare_data.py")
    return check_reproduction() if args.check else build_manifest()


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
