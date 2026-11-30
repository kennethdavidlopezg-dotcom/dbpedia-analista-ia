-- Qué calcula: artefactos y problemas de calidad del texto por categoría en train.
-- Por qué: si un artefacto se concentra en una categoría, las comparaciones de SQ2-SQ5 entre
--   categorías quedan sesgadas por él y no por el contenido.
-- Subpregunta: SQ1.
-- Precauciones: denominador = n (40.000 por categoría en train). n_in_duplicate_content cuenta
--   todas las filas cuyo contenido exacto aparece más de una vez en train (incluida la primera).
WITH dup AS (
    SELECT content FROM articles WHERE split = 'train' GROUP BY content HAVING count(*) > 1
)
SELECT
    label,
    category,
    count(*) AS n,
    count(*) FILTER (WHERE content IN (SELECT content FROM dup)) AS n_in_duplicate_content,
    count(*) FILTER (WHERE is_fragment) AS n_fragment_lt40,
    round(100.0 * count(*) FILTER (WHERE is_fragment) / count(*), 2) AS pct_fragment_lt40,
    count(*) FILTER (WHERE has_glued_sentence) AS n_glued_sentence,
    round(100.0 * count(*) FILTER (WHERE has_glued_sentence) / count(*), 2) AS pct_glued_sentence,
    count(*) FILTER (WHERE has_non_ascii) AS n_non_ascii,
    round(100.0 * count(*) FILTER (WHERE has_non_ascii) / count(*), 2) AS pct_non_ascii
FROM articles_full
WHERE split = 'train'
GROUP BY label, category
ORDER BY label;
