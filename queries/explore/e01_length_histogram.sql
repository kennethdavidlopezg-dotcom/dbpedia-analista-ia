-- Qué calcula: histograma de la longitud del contenido limpio (n_chars) en tramos de 50 caracteres.
-- Por qué: revela si la longitud tiene un tope artificial antes de compararla entre categorías.
-- Subpregunta: SQ2.
-- Precauciones: los tramos >= 1000 se agrupan para que el CSV sea legible; pct sobre el total del split.
--   cum_pct_up_to_bin = % del split con n_chars < bin_start + 50 (acumulado hasta ese tramo).
SELECT
    split,
    CASE WHEN n_chars >= 1000 THEN 1000 ELSE (n_chars // 50) * 50 END AS bin_start,
    count(*) AS n_articles,
    sum(count(*)) OVER (PARTITION BY split) AS n_split,
    round(100.0 * count(*) / sum(count(*)) OVER (PARTITION BY split), 2) AS pct_of_split,
    round(100.0 * sum(count(*)) OVER (PARTITION BY split ORDER BY bin_start)
          / sum(count(*)) OVER (PARTITION BY split), 2) AS cum_pct_up_to_bin
FROM articles_full
GROUP BY split, bin_start
ORDER BY split, bin_start;
