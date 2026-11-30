-- Qué calcula: comprobaciones de las etiquetas: suma por categorías = total, 14 etiquetas,
--   todas con nombre (join con `categories` sin pérdidas) y reparto exacto 40.000 / 5.000.
-- Por qué: todos los porcentajes por categoría usan estos denominadores.
-- Subpregunta: SQ1-SQ5.
-- Precauciones: el JOIN de articles_full eliminaría en silencio una etiqueta sin nombre;
--   por eso se compara con la tabla `articles` sin unir.
WITH per_label AS (
    SELECT split, label, count(*) AS n FROM articles GROUP BY split, label
)
SELECT 'c02_sum_by_label' AS check_id,
       'suma de filas por etiqueta = filas totales' AS description,
       (SELECT count(*) FROM articles)::VARCHAR AS expected,
       (SELECT sum(n) FROM per_label)::VARCHAR AS observed,
       (SELECT count(*) FROM articles) = (SELECT sum(n) FROM per_label) AS passed
UNION ALL
SELECT 'c02_distinct_labels', 'etiquetas distintas en cada split = 14',
       '14 / 14',
       (SELECT count(DISTINCT label) FROM articles WHERE split = 'train') || ' / ' ||
       (SELECT count(DISTINCT label) FROM articles WHERE split = 'test'),
       (SELECT count(DISTINCT label) FROM articles WHERE split = 'train') = 14
       AND (SELECT count(DISTINCT label) FROM articles WHERE split = 'test') = 14
UNION ALL
SELECT 'c02_all_labels_named', 'filas de articles_full (con nombre) = filas de articles',
       (SELECT count(*) FROM articles)::VARCHAR,
       (SELECT count(*) FROM articles_full)::VARCHAR,
       (SELECT count(*) FROM articles) = (SELECT count(*) FROM articles_full)
UNION ALL
SELECT 'c02_balanced', 'todas las etiquetas tienen 40.000 (train) y 5.000 (test) filas',
       '28 grupos correctos',
       count(*) FILTER (WHERE (split = 'train' AND n = 40000) OR (split = 'test' AND n = 5000)) || ' grupos correctos',
       count(*) FILTER (WHERE (split = 'train' AND n = 40000) OR (split = 'test' AND n = 5000)) = 28
FROM per_label
ORDER BY check_id;
