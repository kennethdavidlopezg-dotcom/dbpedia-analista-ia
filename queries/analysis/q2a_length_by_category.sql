-- Qué calcula: distribución de la longitud del contenido limpio (caracteres y palabras) por
--   split y categoría: cuartiles, P90, media y artículos por encima de 500 caracteres.
-- Por qué: la longitud es el rasgo cuantitativo principal disponible; se usan cuartiles porque
--   la distribución tiene una cola larga y la media es sensible a ella.
-- Subpregunta: SQ2.
-- Precauciones: casi todos los textos están por debajo de ~500 caracteres (ver explore/e01),
--   así que n_chars NO mide la longitud del artículo de Wikipedia sino la del resumen recortado.
--   quantile_cont interpola; se redondea a 1 decimal. Las cifras de test (n=5.000) sirven para comprobar estabilidad.
SELECT
    split,
    label,
    category,
    count(*) AS n,
    round(quantile_cont(n_chars, 0.25), 1) AS chars_p25,
    round(quantile_cont(n_chars, 0.50), 1) AS chars_median,
    round(quantile_cont(n_chars, 0.75), 1) AS chars_p75,
    round(quantile_cont(n_chars, 0.90), 1) AS chars_p90,
    round(avg(n_chars), 1) AS chars_mean,
    round(quantile_cont(n_words, 0.50), 1) AS words_median,
    count(*) FILTER (WHERE n_chars > 500) AS n_over_500_chars,
    round(100.0 * count(*) FILTER (WHERE n_chars > 500) / count(*), 2) AS pct_over_500_chars
FROM articles_full
GROUP BY split, label, category
ORDER BY split DESC, label;
