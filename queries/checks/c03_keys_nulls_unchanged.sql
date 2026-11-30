-- Qué calcula: claves únicas, ausencia de nulos y que title/content/label de `articles` son
--   idénticos a los del Parquet original fila a fila (antes vs. después de preparar).
-- Por qué: garantiza que no hay duplicados accidentales por JOIN y que no se alteró el texto.
-- Subpregunta: SQ1-SQ5.
-- Precauciones: la comparación usa IS DISTINCT FROM para tratar bien un posible NULL.
WITH raw AS (
    SELECT 'train' AS split, file_row_number, label, title, content
    FROM read_parquet('data/raw/dbpedia_14/train-00000-of-00001.parquet', file_row_number = true)
    UNION ALL
    SELECT 'test', file_row_number, label, title, content
    FROM read_parquet('data/raw/dbpedia_14/test-00000-of-00001.parquet', file_row_number = true)
),
diff AS (
    SELECT count(*) AS n_compared,
           count(*) FILTER (WHERE a.label IS DISTINCT FROM r.label
                               OR a.title IS DISTINCT FROM r.title
                               OR a.content IS DISTINCT FROM r.content) AS n_different
    FROM articles a
    JOIN raw r ON r.split = a.split AND r.file_row_number = a.row_in_file
)
SELECT 'c03_unique_article_id' AS check_id, 'article_id único en articles y en article_features' AS description,
       '0 repetidos' AS expected,
       ((SELECT count(*) - count(DISTINCT article_id) FROM articles)
        + (SELECT count(*) - count(DISTINCT article_id) FROM article_features)) || ' repetidos' AS observed,
       (SELECT count(*) - count(DISTINCT article_id) FROM articles) = 0
       AND (SELECT count(*) - count(DISTINCT article_id) FROM article_features) = 0 AS passed
UNION ALL
SELECT 'c03_no_nulls', 'sin NULL en label, title, content', '0',
       (SELECT count(*) FROM articles WHERE label IS NULL OR title IS NULL OR content IS NULL)::VARCHAR,
       (SELECT count(*) FROM articles WHERE label IS NULL OR title IS NULL OR content IS NULL) = 0
UNION ALL
SELECT 'c03_text_unchanged', 'filas de articles distintas del Parquet original (de ' || n_compared || ' comparadas)',
       '0', n_different::VARCHAR, n_different = 0 AND n_compared = 630000
FROM diff
ORDER BY check_id;
