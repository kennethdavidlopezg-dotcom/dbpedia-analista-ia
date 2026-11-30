-- Qué calcula: frecuencia global de artefactos del texto por split.
-- Por qué: cada artefacto condiciona qué medidas son válidas (p. ej. sin comas no hay cláusulas;
--   con frases pegadas no se pueden contar frases por puntos).
-- Subpregunta: SQ1.
-- Precauciones: denominador = artículos del split (n_split).
SELECT
    split,
    count(*) AS n_split,
    count(*) FILTER (WHERE has_leading_space) AS n_leading_space,
    count(*) FILTER (WHERE has_comma) AS n_with_comma,
    count(*) FILTER (WHERE strpos(content, '"') > 0 OR strpos(title, '"') > 0) AS n_with_double_quote,
    count(*) FILTER (WHERE has_glued_sentence) AS n_glued_sentence,
    count(*) FILTER (WHERE is_fragment) AS n_fragment_lt40,
    count(*) FILTER (WHERE has_non_ascii) AS n_non_ascii,
    count(*) FILTER (WHERE regexp_matches(content, '\s{2,}')) AS n_multiple_spaces,
    count(*) FILTER (WHERE title_disambiguator IS NOT NULL) AS n_title_disambiguator
FROM articles_full
GROUP BY split
ORDER BY split;
