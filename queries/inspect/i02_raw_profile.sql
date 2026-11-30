-- Qué calcula: perfil del Parquet original por split: filas, nulos, vacíos, valores distintos
--   y rango de etiquetas.
-- Por qué: son las cifras "antes de preparar" con las que checks/c01 contrasta la base DuckDB.
-- Subpregunta: SQ1.
-- Precauciones: count(DISTINCT) ignora NULL; por eso los nulos se cuentan aparte.
WITH raw AS (
    SELECT 'train' AS split, * FROM 'data/raw/dbpedia_14/train-00000-of-00001.parquet'
    UNION ALL
    SELECT 'test', * FROM 'data/raw/dbpedia_14/test-00000-of-00001.parquet'
)
SELECT
    split,
    count(*) AS n_rows,
    count(*) FILTER (WHERE label IS NULL) AS null_label,
    count(*) FILTER (WHERE title IS NULL) AS null_title,
    count(*) FILTER (WHERE content IS NULL) AS null_content,
    count(*) FILTER (WHERE trim(title) = '') AS empty_title,
    count(*) FILTER (WHERE trim(content) = '') AS empty_content,
    count(DISTINCT label) AS distinct_labels,
    min(label) AS min_label,
    max(label) AS max_label,
    count(DISTINCT title) AS distinct_titles,
    count(DISTINCT content) AS distinct_contents
FROM raw
GROUP BY split
ORDER BY split;
