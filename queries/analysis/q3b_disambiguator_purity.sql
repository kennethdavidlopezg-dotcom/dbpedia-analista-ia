-- Qué calcula: para cada palabra final de desambiguador con al menos 100 títulos en train,
--   en cuántas categorías aparece y qué parte pertenece a la categoría dominante.
-- Por qué: si "(film)" aparece casi solo en Film, el título por sí solo ya revela la clase;
--   si una palabra se reparte, señala solapamiento real entre categorías.
-- Subpregunta: SQ3.
-- Precauciones: umbral de 100 títulos para no sacar conclusiones de palabras raras.
--   dominant_share = títulos de la categoría dominante / n_titles de esa palabra.
WITH d AS (
    SELECT regexp_extract(title_disambiguator, '([^ ]+)$', 1) AS head, category, count(*) AS n
    FROM articles_full
    WHERE split = 'train' AND title_disambiguator IS NOT NULL
    GROUP BY head, category
),
ranked AS (
    SELECT *, sum(n) OVER (PARTITION BY head) AS n_titles,
           row_number() OVER (PARTITION BY head ORDER BY n DESC, category) AS rn,
           count(*) OVER (PARTITION BY head) AS n_categories
    FROM d
)
SELECT
    head AS disambiguator_word,
    n_titles,
    n_categories,
    category AS dominant_category,
    n AS n_dominant,
    round(100.0 * n / n_titles, 2) AS dominant_share
FROM ranked
WHERE rn = 1 AND n_titles >= 100
ORDER BY n_titles DESC, head;
