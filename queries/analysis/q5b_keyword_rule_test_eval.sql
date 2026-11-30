-- Qué calcula: precisión, cobertura (recall) y F1 en TEST de la regla de una palabra elegida
--   en train para cada categoría (keyword_scores_train, rank = 1).
-- Por qué: comprueba si la separabilidad léxica observada en train se mantiene en datos no
--   usados para elegir la regla.
-- Subpregunta: SQ5.
-- Precauciones: denominadores: precision = docs de test con la palabra (tp + fp);
--   recall = docs de test de la categoría (n_class = 5.000). 17 contenidos de test también
--   están en train (q1b); su efecto máximo es 17 de 70.000 documentos.
WITH rules AS (
    SELECT label, word FROM keyword_scores_train WHERE rank = 1
),
hits AS (
    SELECT r.label AS rule_label, r.word, d.label AS true_label
    FROM rules r
    JOIN doc_words d ON d.word = r.word AND d.split = 'test'
),
counts AS (
    SELECT rule_label AS label, any_value(word) AS word,
           count(*) FILTER (WHERE true_label = rule_label) AS tp,
           count(*) FILTER (WHERE true_label <> rule_label) AS fp
    FROM hits GROUP BY rule_label
),
class_size AS (
    SELECT label, count(*) AS n_class FROM articles WHERE split = 'test' GROUP BY label
)
SELECT r.label, c.category, r.word, cs.n_class,
       coalesce(k.tp, 0) AS tp, coalesce(k.fp, 0) AS fp, cs.n_class - coalesce(k.tp, 0) AS fn,
       round(coalesce(k.tp, 0) / nullif(coalesce(k.tp, 0) + coalesce(k.fp, 0), 0), 4) AS precision,
       round(coalesce(k.tp, 0) / cs.n_class, 4) AS recall,
       round(2.0 * coalesce(k.tp, 0) / (2 * coalesce(k.tp, 0) + coalesce(k.fp, 0) + cs.n_class - coalesce(k.tp, 0)), 4) AS f1
FROM rules r
JOIN categories c USING (label)
JOIN class_size cs USING (label)
LEFT JOIN counts k USING (label)
ORDER BY r.label;
