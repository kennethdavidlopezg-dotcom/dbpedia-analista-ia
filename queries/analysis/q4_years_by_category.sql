-- Qué calcula: por categoría (train), cuántos textos mencionan al menos un año (1000-2029),
--   la distribución del PRIMER año mencionado y cuántos primeros años son posteriores a 2014.
-- Por qué: las referencias temporales separan categorías "con fecha" (álbumes, películas,
--   personas) de las que no la tienen (pueblos, especies).
-- Subpregunta: SQ4.
-- Precauciones: los cuartiles se calculan SOLO sobre los textos con año (n_with_year), no sobre n.
--   El primer año no siempre es la fecha de creación (puede ser un nacimiento o una cita).
--   n_with_year_and_census: textos con año que además dicen "census" (el año puede ser el del
--   censo, no una fecha de la entidad). DBpedia 2014 es anterior a 2015: un año > 2014
--   indica un plan futuro o una cifra que no es año.
SELECT
    label,
    category,
    count(*) AS n,
    count(first_year) AS n_with_year,
    round(100.0 * count(first_year) / count(*), 2) AS pct_with_year,
    quantile_cont(first_year, 0.25) AS first_year_p25,
    quantile_cont(first_year, 0.50) AS first_year_median,
    quantile_cont(first_year, 0.75) AS first_year_p75,
    count(*) FILTER (WHERE first_year > 2014) AS n_first_year_after_2014,
    round(avg(n_year_mentions), 2) AS mean_year_mentions,
    count(*) FILTER (WHERE first_year IS NOT NULL AND regexp_matches(lower(content), '\bcensus\b')) AS n_with_year_and_census
FROM articles_full
WHERE split = 'train'
GROUP BY label, category
ORDER BY label;
