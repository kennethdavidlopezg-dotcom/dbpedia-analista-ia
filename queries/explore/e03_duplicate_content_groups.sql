-- Qué calcula: grupos de contenido idéntico dentro de cada split (contenido exacto, sin limpiar).
-- Por qué: distingue "filas" de "textos únicos" y comprueba si un mismo texto tiene etiquetas distintas.
-- Subpregunta: SQ1.
-- Precauciones: los títulos son todos distintos; un contenido repetido corresponde a entidades
--   distintas con el mismo resumen (p. ej. ríos homónimos), no necesariamente a un error.
SELECT
    split,
    count(*) AS n_groups,
    sum(n_rows) AS n_rows_in_groups,
    sum(n_rows) - count(*) AS n_extra_rows,
    max(n_rows) AS max_group_size,
    count(*) FILTER (WHERE n_labels > 1) AS n_groups_with_conflicting_labels
FROM (
    SELECT split, content, count(*) AS n_rows, count(DISTINCT label) AS n_labels
    FROM articles
    GROUP BY split, content
    HAVING count(*) > 1
)
GROUP BY split
ORDER BY split;
