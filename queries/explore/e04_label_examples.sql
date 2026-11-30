-- Qué calcula: 3 títulos por etiqueta (los 3 primeros por orden alfabético en train).
-- Por qué: permite verificar a mano que la correspondencia label -> categoría es correcta.
-- Subpregunta: todas (validez del mapeo de categorías).
-- Precauciones: es una inspección cualitativa, no una muestra aleatoria.
SELECT label, category, title
FROM (
    SELECT label, category, title, row_number() OVER (PARTITION BY label ORDER BY title) AS rn
    FROM articles_full
    WHERE split = 'train' AND regexp_matches(title, '^[A-Z]')
)
WHERE rn <= 3
ORDER BY label, title;
