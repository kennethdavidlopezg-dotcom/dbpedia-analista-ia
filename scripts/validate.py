"""
Step 6. Independent validation of the published results.

Three layers, all written to results/checks/:
  1. queries/checks/*.sql      SQL controls on the database (before/after counts, keys,
                               unchanged text, alternative formulations).
  2. independent_checks.csv    every key figure of results/ recomputed in pure Python from the
                               ORIGINAL Parquet files, read with pyarrow (no DuckDB involved),
                               plus arithmetic consistency of the published CSVs.
  3. c05_manual_sample.csv     a seeded random sample of 30 articles with their derived
                               features, for a person to check by eye.

    uv run scripts/validate.py

Exit code 1 if any check fails.
"""

import csv
import os
import re
import statistics
import sys
from collections import Counter, defaultdict

import duckdb
import pyarrow.parquet as pq

from common import DATABASE_PATH, RESULTS_DIR, ROOT, csv_cell, raw_path, run_query_dir

# Same definitions as queries/prepare/03_create_article_features.sql, rewritten for Python `re`.
# re.ASCII makes \b and \s behave like DuckDB's RE2 engine (ASCII word characters only).
WHITESPACE = re.compile(r"[\t\n\f\r ]+")
YEAR = re.compile(r"\b(1[0-9]{3}|20[0-2][0-9])\b", re.ASCII)
DEFINITION = re.compile(r"^[^.]{0,250}? (is|was|are|were) (a|an|the) ")
GLUED = re.compile(r"[a-z]\.[A-Z]")
DISAMBIGUATOR = re.compile(r"\(([^()]*)\)\Z")
WORD = re.compile(r"[a-z]{3,}")


def read_csv(relative_path):
    with open(RESULTS_DIR / relative_path, encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle))


def num(text):
    return float(text) if text not in ("", None) else None


class Checker:
    def __init__(self):
        self.rows = []

    def add(self, check_id, description, published, recomputed, tolerance=0.0):
        if isinstance(published, (int, float)) and isinstance(recomputed, (int, float)):
            passed = abs(published - recomputed) <= tolerance
        else:
            passed = published == recomputed
        self.rows.append((check_id, description, published, recomputed, passed))
        print(f"[{' OK  ' if passed else 'FALLO'}] {check_id}: {description}")

    def save(self, path):
        lines = ["check_id,description,published_value,recomputed_value,passed"]
        lines += [",".join(csv_cell(v) for v in row) for row in self.rows]
        path.write_text("\n".join(lines) + "\n", encoding="utf-8")
        return sum(1 for row in self.rows if not row[4])


def load_split(split):
    table = pq.read_table(ROOT / raw_path(split), columns=["label", "title", "content"])
    return table.num_rows, table.column("label").to_pylist(), table.column("title").to_pylist(), \
        table.column("content").to_pylist()


def features(title, content):
    clean = WHITESPACE.sub(" ", content).strip(" ")
    years = YEAR.findall(clean)
    disamb = DISAMBIGUATOR.search(title)
    return {
        "n_chars": len(clean),
        "n_words": len(clean.split(" ")),
        "first_year": int(years[0]) if years else None,
        "has_definition": DEFINITION.search(clean) is not None,
        "has_glued": GLUED.search(content) is not None,
        "is_fragment": len(clean) < 40,
        "has_disambiguator": bool(disamb and disamb.group(1)),
        "census": bool(years) and re.search(r"\bcensus\b", content.lower(), re.ASCII) is not None,
    }


def python_checks(check):
    data = {split: load_split(split) for split in ("train", "test")}

    # --- Row counts and labels (inspect/i02, i03) ---
    i02 = {row["split"]: row for row in read_csv("inspect/i02_raw_profile.csv")}
    i03 = {(row["split"], int(row["label"])): int(row["n_rows"]) for row in read_csv("inspect/i03_raw_label_counts.csv")}
    for split, (_, labels, _, contents) in data.items():
        metadata_rows = pq.ParquetFile(ROOT / raw_path(split)).metadata.num_rows
        check.add(f"py_rows_{split}", f"filas de {split}: inspect/i02 vs. metadata Parquet (pyarrow)",
                  int(i02[split]["n_rows"]), metadata_rows)
        counts = Counter(labels)
        check.add(f"py_labels_{split}", f"recuento por etiqueta de {split}: inspect/i03 vs. pyarrow",
                  sorted((k[1], v) for k, v in i03.items() if k[0] == split), sorted(counts.items()))
        check.add(f"py_distinct_content_{split}", f"contenidos distintos en {split}: inspect/i02 vs. Python",
                  int(i02[split]["distinct_contents"]), len(set(contents)))

    # --- Per-article features, grouped by (split, label) ---
    stats = defaultdict(lambda: defaultdict(list))
    for split, (_, labels, titles, contents) in data.items():
        for label, title, content in zip(labels, titles, contents, strict=True):
            f = features(title, content)
            group = stats[(split, label)]
            for key, value in f.items():
                group[key].append(value)

    # SQ1: q1a (train)
    for row in read_csv("analysis/q1a_quality_by_category.csv"):
        g = stats[("train", int(row["label"]))]
        check.add(f"py_q1a_fragment_{row['label']}", f"q1a fragmentos <40 ({row['category']})",
                  int(row["n_fragment_lt40"]), sum(g["is_fragment"]))
        check.add(f"py_q1a_glued_{row['label']}", f"q1a frases pegadas ({row['category']})",
                  int(row["n_glued_sentence"]), sum(g["has_glued"]))

    # SQ1: explore/e03 duplicates and q1b train-test overlap
    train_contents = data["train"][3]
    repeated = {c: n for c, n in Counter(train_contents).items() if n > 1}
    e03 = read_csv("explore/e03_duplicate_content_groups.csv")[0]
    check.add("py_e03_groups", "grupos de contenido repetido en train", int(e03["n_groups"]), len(repeated))
    check.add("py_e03_rows", "filas en grupos de contenido repetido en train",
              int(e03["n_rows_in_groups"]), sum(repeated.values()))
    q1b = read_csv("analysis/q1b_train_test_overlap.csv")
    train_set, train_titles = set(train_contents), set(data["train"][2])
    check.add("py_q1b_content_overlap", "artículos de test con contenido presente en train",
              len({r["test_article_id"] for r in q1b if r["same_content"] == "True"}),
              sum(1 for c in data["test"][3] if c in train_set))
    check.add("py_q1b_title_overlap", "artículos de test con título presente en train",
              len({r["test_article_id"] for r in q1b if r["same_title"] == "True"}),
              sum(1 for t in data["test"][2] if t in train_titles))

    # SQ2: q2a medians and counts over 500 chars (train and test)
    for row in read_csv("analysis/q2a_length_by_category.csv"):
        g = stats[(row["split"], int(row["label"]))]
        key = f"{row['split']}_{row['label']}"
        check.add(f"py_q2a_n_{key}", f"q2a n ({row['split']}, {row['category']})", int(row["n"]), len(g["n_chars"]))
        check.add(f"py_q2a_median_chars_{key}", f"q2a mediana de caracteres ({row['split']}, {row['category']})",
                  num(row["chars_median"]), round(statistics.median(g["n_chars"]), 1))
        check.add(f"py_q2a_median_words_{key}", f"q2a mediana de palabras ({row['split']}, {row['category']})",
                  num(row["words_median"]), round(statistics.median(g["n_words"]), 1))
        check.add(f"py_q2a_over500_{key}", f"q2a textos > 500 caracteres ({row['split']}, {row['category']})",
                  int(row["n_over_500_chars"]), sum(1 for v in g["n_chars"] if v > 500))

    # SQ3: q3a disambiguators and definition pattern (train)
    for row in read_csv("analysis/q3a_title_and_definition_by_category.csv"):
        g = stats[("train", int(row["label"]))]
        check.add(f"py_q3a_disamb_{row['label']}", f"q3a títulos con desambiguador ({row['category']})",
                  int(row["n_with_disambiguator"]), sum(g["has_disambiguator"]))
        check.add(f"py_q3a_definition_{row['label']}", f"q3a frase definitoria ({row['category']})",
                  int(row["n_with_definition"]), sum(g["has_definition"]))

    # SQ4: q4 years (train)
    for row in read_csv("analysis/q4_years_by_category.csv"):
        g = stats[("train", int(row["label"]))]
        years = [y for y in g["first_year"] if y is not None]
        check.add(f"py_q4_with_year_{row['label']}", f"q4 textos con año ({row['category']})",
                  int(row["n_with_year"]), len(years))
        check.add(f"py_q4_median_year_{row['label']}", f"q4 mediana del primer año ({row['category']})",
                  num(row["first_year_median"]), float(statistics.median(years)))
        check.add(f"py_q4_census_{row['label']}", f"q4 textos con año y 'census' ({row['category']})",
                  int(row["n_with_year_and_census"]), sum(g["census"]))

    # SQ5: q5b and q5c recomputed on test with the words chosen in train (q5a, rank 1)
    rules = {int(r["label"]): r["word"] for r in read_csv("analysis/q5a_keyword_candidates_train.csv") if r["rank"] == "1"}
    tp, fp = Counter(), Counter()
    outcomes = Counter()
    for label, content in zip(data["test"][1], data["test"][3], strict=True):
        words = set(WORD.findall(content.lower()))
        fired = [rule_label for rule_label, word in rules.items() if word in words]
        for rule_label in fired:
            (tp if rule_label == label else fp)[rule_label] += 1
        if not fired:
            outcomes["1_no_rule"] += 1
        elif len(fired) > 1:
            outcomes["2_ambiguous"] += 1
        elif fired[0] == label:
            outcomes["3_single_correct"] += 1
        else:
            outcomes["4_single_wrong"] += 1
    for row in read_csv("analysis/q5b_keyword_rule_test_eval.csv"):
        label = int(row["label"])
        check.add(f"py_q5b_tp_fp_{label}", f"q5b tp/fp de '{row['word']}' en test ({row['category']})",
                  (int(row["tp"]), int(row["fp"])), (tp[label], fp[label]))
    q5c = {row["outcome"]: int(row["n_docs"]) for row in read_csv("analysis/q5c_keyword_classifier_test.csv")}
    check.add("py_q5c_outcomes", "q5c documentos por resultado del clasificador", sorted(q5c.items()), sorted(outcomes.items()))


# DuckDB rounds exact halves away from zero (96.645 -> 96.65) while Python's round() works on the
# binary float (96.64499... -> 96.64), so a recomputed percentage may differ by one hundredth.
ROUNDING_TOLERANCE = 0.0100001


def consistency_checks(check):
    """Arithmetic consistency of the published CSVs: totals and percentages vs. their n."""
    q1a = read_csv("analysis/q1a_quality_by_category.csv")
    check.add("sum_q1a_n", "q1a: suma de n por categoría = filas de train", 560000, sum(int(r["n"]) for r in q1a))
    for r in q1a:
        check.add(f"pct_q1a_glued_{r['label']}", f"q1a: pct frases pegadas = n/40.000 ({r['category']})",
                  num(r["pct_glued_sentence"]), round(100 * int(r["n_glued_sentence"]) / int(r["n"]), 2), ROUNDING_TOLERANCE)
    q2a = read_csv("analysis/q2a_length_by_category.csv")
    for split, total in (("train", 560000), ("test", 70000)):
        check.add(f"sum_q2a_n_{split}", f"q2a: suma de n = filas de {split}", total,
                  sum(int(r["n"]) for r in q2a if r["split"] == split))
    for r in q2a:
        check.add(f"order_q2a_{r['split']}_{r['label']}", f"q2a: p25 <= mediana <= p75 <= p90 ({r['split']}, {r['category']})",
                  True, num(r["chars_p25"]) <= num(r["chars_median"]) <= num(r["chars_p75"]) <= num(r["chars_p90"]))
    q4 = read_csv("analysis/q4_years_by_category.csv")
    for r in q4:
        check.add(f"pct_q4_{r['label']}", f"q4: pct con año = n_with_year/n ({r['category']})",
                  num(r["pct_with_year"]), round(100 * int(r["n_with_year"]) / int(r["n"]), 2), ROUNDING_TOLERANCE)
    q5b = read_csv("analysis/q5b_keyword_rule_test_eval.csv")
    for r in q5b:
        check.add(f"sum_q5b_{r['label']}", f"q5b: tp + fn = n_class ({r['category']})",
                  int(r["n_class"]), int(r["tp"]) + int(r["fn"]))
    q5c = read_csv("analysis/q5c_keyword_classifier_test.csv")
    check.add("sum_q5c_docs", "q5c: suma de documentos = 70.000 (ninguno se descarta)", 70000, sum(int(r["n_docs"]) for r in q5c))
    check.add("sum_q5c_pct", "q5c: suma de porcentajes = 100 (redondeo)", 100.0, sum(num(r["pct_of_test"]) for r in q5c), 0.05)


def main():
    if not DATABASE_PATH.exists():
        sys.exit("[FALLO] No existe data/analysis.duckdb: ejecuta antes scripts/prepare_data.py")
    os.chdir(ROOT)  # checks read the raw Parquet files by relative path
    print("== 1. Controles SQL (queries/checks) ==")
    with duckdb.connect(str(DATABASE_PATH), read_only=True) as connection:
        failures = run_query_dir("checks", connection)
    for path in sorted((RESULTS_DIR / "checks").glob("c0*.csv")):
        rows = list(csv.DictReader(open(path, encoding="utf-8", newline="")))
        if rows and "passed" in rows[0]:
            for row in rows:
                ok = row["passed"] == "True"
                failures += not ok
                print(f"[{' OK  ' if ok else 'FALLO'}] {row['check_id']}: {row['description']} "
                      f"(esperado {row['expected']}, observado {row['observed']})")

    print("\n== 2. Recálculo independiente en Python (pyarrow + re) ==")
    check = Checker()
    python_checks(check)
    consistency_checks(check)
    failures += check.save(RESULTS_DIR / "checks" / "independent_checks.csv")

    total = len(check.rows)
    print(f"\n{total} comprobaciones independientes guardadas en results/checks/independent_checks.csv")
    print("VALIDACIÓN CORRECTA" if failures == 0 else f"VALIDACIÓN CON {failures} FALLO/S")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
