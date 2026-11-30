-- Qué calcula: muestra pseudoaleatoria de 30 artículos de train (semilla 42) con sus rasgos
--   derivados, para revisarlos a mano frente al texto.
-- Por qué: las regex de prepare/03 (año, frase definitoria, desambiguador) son heurísticas;
--   una persona debe poder ver si aciertan en casos reales.
-- Subpregunta: SQ1-SQ4 (validez de las definiciones).
-- Precauciones: n = 30; sirve para detectar errores de definición, NO para estimar porcentajes
--   del conjunto completo. Orden = hash(article_id, 42): fijo con DuckDB 1.5.6.
SELECT article_id, label, category, title, title_disambiguator, n_chars, n_words,
       first_year, n_year_mentions, has_definition, has_glued_sentence, is_fragment,
       left(trim(content), 220) AS content_start
FROM articles_full
WHERE split = 'train'
ORDER BY hash(article_id, 42), article_id
LIMIT 30;
