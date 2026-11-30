-- Qué calcula: artículos de test cuyo título o contenido exacto también aparece en train,
--   con la etiqueta en cada split.
-- Por qué: un texto presente en ambos splits infla cualquier evaluación sobre test (SQ5).
-- Subpregunta: SQ1 (y validez de SQ5).
-- Precauciones: coincidencia exacta de cadenas; no detecta textos casi idénticos. Se usan dos
--   JOIN de igualdad unidos con UNION (un JOIN con OR tardaba ~115 s por no poder usar hash join).
WITH matches AS (
    SELECT te.article_id AS test_id, tr.article_id AS train_id
    FROM articles te JOIN articles tr ON tr.content = te.content
    WHERE te.split = 'test' AND tr.split = 'train'
    UNION
    SELECT te.article_id, tr.article_id
    FROM articles te JOIN articles tr ON tr.title = te.title
    WHERE te.split = 'test' AND tr.split = 'train'
)
SELECT
    te.article_id AS test_article_id,
    tr.article_id AS train_article_id,
    te.title = tr.title AS same_title,
    te.content = tr.content AS same_content,
    te.label AS test_label,
    tr.label AS train_label,
    te.title AS test_title,
    tr.title AS train_title
FROM matches m
JOIN articles te ON te.article_id = m.test_id
JOIN articles tr ON tr.article_id = m.train_id
ORDER BY te.article_id, tr.article_id;
