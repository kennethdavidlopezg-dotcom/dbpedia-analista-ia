-- Qué calcula: por categoría (train), cuántos títulos llevan desambiguador final entre
--   paréntesis, cuál es su palabra final más frecuente, y cuántos textos abren con una frase
--   definitoria ("X is/was a/an/the ...").
-- Por qué: mide cuánto se parecen las categorías en la forma de nombrar y definir la entidad.
-- Subpregunta: SQ3.
-- Precauciones: palabra final del desambiguador = último fragmento sin espacios, en minúsculas
--   ("(1965 film)" -> "film"). Algunos paréntesis forman parte del nombre y no
--   son desambiguadores ("I Am America (And So Can You!)"). has_definition es una heurística (ver prepare/03).
--   top_disambiguator_share = títulos con la palabra más frecuente / títulos con desambiguador.
WITH d AS (
    SELECT label, regexp_extract(title_disambiguator, '([^ ]+)$', 1) AS head, count(*) AS n_head
    FROM articles_full
    WHERE split = 'train' AND title_disambiguator IS NOT NULL
    GROUP BY label, head
),
top AS (
    SELECT label, head, n_head
    FROM (SELECT *, row_number() OVER (PARTITION BY label ORDER BY n_head DESC, head) AS rn FROM d)
    WHERE rn = 1
)
SELECT
    a.label,
    a.category,
    count(*) AS n,
    count(*) FILTER (WHERE a.title_disambiguator IS NOT NULL) AS n_with_disambiguator,
    round(100.0 * count(*) FILTER (WHERE a.title_disambiguator IS NOT NULL) / count(*), 2) AS pct_with_disambiguator,
    any_value(t.head) AS top_disambiguator_word,
    any_value(t.n_head) AS n_top_disambiguator,
    round(100.0 * any_value(t.n_head) / count(*) FILTER (WHERE a.title_disambiguator IS NOT NULL), 2) AS top_disambiguator_share,
    count(*) FILTER (WHERE a.has_definition) AS n_with_definition,
    round(100.0 * count(*) FILTER (WHERE a.has_definition) / count(*), 2) AS pct_with_definition
FROM articles_full a
LEFT JOIN top t USING (label)
WHERE a.split = 'train'
GROUP BY a.label, a.category
ORDER BY a.label;
