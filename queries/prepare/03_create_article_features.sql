-- Qué calcula: tabla `article_features` con rasgos derivados de cada artículo (1 fila por artículo).
-- Por qué: centraliza la definición de cada rasgo en un solo sitio; todas las consultas usan
--   la misma definición y validate.py la recalcula de forma independiente en Python.
-- Subpregunta: SQ1 (artefactos), SQ2 (longitud), SQ3 (título y frase definitoria), SQ4 (años).
-- Precauciones:
--   * clean_content = espacios colapsados + trim. Se mide sobre él porque TODOS los textos
--     empiezan con un espacio y algunos tienen espacios dobles o finales.
--   * n_words cuenta palabras separadas por espacios: las comas se eliminaron del dataset,
--     así que no se pueden contar cláusulas ni listas.
--   * Año = número aislado entre 1000 y 2029. Es una aproximación: puede capturar cifras que no
--     son años (p. ej. "1500 metres"); validate.py incluye una muestra manual para estimarlo.
--   * has_definition = el texto, antes del primer punto, contiene "is|was|are|were a|an|the".
--     Una abreviatura con punto (Inc., St.) antes del verbo produce un falso negativo.
CREATE TABLE article_features AS
WITH base AS (
    SELECT
        article_id,
        title,
        content,
        trim(regexp_replace(content, '\s+', ' ', 'g')) AS clean_content
    FROM articles
)
SELECT
    article_id,
    length(clean_content) AS n_chars,
    len(string_split(clean_content, ' ')) AS n_words,
    content LIKE ' %' AS has_leading_space,
    strpos(content, ',') > 0 AS has_comma,
    regexp_matches(content, '[a-z]\.[A-Z]') AS has_glued_sentence,
    length(clean_content) < 40 AS is_fragment,
    regexp_matches(content, '[^\x00-\x7F]') AS has_non_ascii,
    lower(nullif(regexp_extract(title, '\(([^()]*)\)$', 1), '')) AS title_disambiguator,
    len(regexp_extract_all(clean_content, '\b(1[0-9]{3}|20[0-2][0-9])\b', 1)) AS n_year_mentions,
    TRY_CAST(regexp_extract(clean_content, '\b(1[0-9]{3}|20[0-2][0-9])\b', 1) AS INTEGER) AS first_year,
    regexp_matches(clean_content, '^[^.]{0,250}? (is|was|are|were) (a|an|the) ') AS has_definition
FROM base;
