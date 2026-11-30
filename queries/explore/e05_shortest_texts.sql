-- Qué calcula: los 20 textos más cortos de train (texto limpio), con su categoría.
-- Por qué: muestra de dónde salen los "fragmentos" (< 40 caracteres): textos cortados en una
--   abreviatura con punto, no resúmenes reales.
-- Subpregunta: SQ1.
-- Precauciones: es una lista de casos extremos, no una muestra representativa.
SELECT article_id, category, title, n_chars, trim(content) AS content
FROM articles_full
WHERE split = 'train'
ORDER BY n_chars, article_id
LIMIT 20;
