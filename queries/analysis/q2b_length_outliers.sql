-- Qué calcula: valores anómalos de longitud por categoría en train con la regla de Tukey
--   (por debajo de P25 - 1,5·IQR o por encima de P75 + 1,5·IQR, calculados por categoría).
-- Por qué: separa la variación normal de los textos extremos (fragmentos o listas taxonómicas).
-- Subpregunta: SQ2.
-- Precauciones: es una regla descriptiva, no una prueba estadística. Denominador = n.
WITH limits AS (
    SELECT label,
           quantile_cont(n_chars, 0.25) - 1.5 * (quantile_cont(n_chars, 0.75) - quantile_cont(n_chars, 0.25)) AS low,
           quantile_cont(n_chars, 0.75) + 1.5 * (quantile_cont(n_chars, 0.75) - quantile_cont(n_chars, 0.25)) AS high
    FROM articles_full WHERE split = 'train' GROUP BY label
)
SELECT
    a.label,
    a.category,
    count(*) AS n,
    round(any_value(l.low), 1) AS lower_fence,
    round(any_value(l.high), 1) AS upper_fence,
    count(*) FILTER (WHERE a.n_chars < l.low) AS n_low_outliers,
    count(*) FILTER (WHERE a.n_chars > l.high) AS n_high_outliers,
    round(100.0 * count(*) FILTER (WHERE a.n_chars < l.low OR a.n_chars > l.high) / count(*), 2) AS pct_outliers,
    max(a.n_chars) AS max_chars
FROM articles_full a
JOIN limits l USING (label)
WHERE a.split = 'train'
GROUP BY a.label, a.category
ORDER BY a.label;
