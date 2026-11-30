-- Qué calcula: clasificador combinado con las 14 reglas de una palabra sobre TEST. Cada
--   documento queda en uno de cuatro estados: ninguna regla se activa, varias se activan
--   (ambiguo), una sola se activa y acierta, o una sola se activa y falla.
-- Por qué: responde "¿cuántos documentos se clasifican correctamente solo con 14 palabras?"
--   con un denominador explícito (todos los documentos de test).
-- Subpregunta: SQ5.
-- Precauciones: pct_of_test usa como denominador n_test = 70.000; los ambiguos y los que no
--   activan ninguna regla cuentan como NO acertados (no se descartan).
WITH rules AS (
    SELECT label, word FROM keyword_scores_train WHERE rank = 1
),
fired AS (
    SELECT d.article_id, count(*) AS n_rules, min(r.label) AS predicted_label
    FROM doc_words d
    JOIN rules r ON r.word = d.word
    WHERE d.split = 'test'
    GROUP BY d.article_id
),
outcome AS (
    SELECT a.article_id,
           CASE WHEN f.n_rules IS NULL THEN '1_no_rule'
                WHEN f.n_rules > 1 THEN '2_ambiguous'
                WHEN f.predicted_label = a.label THEN '3_single_correct'
                ELSE '4_single_wrong' END AS outcome
    FROM articles a
    LEFT JOIN fired f USING (article_id)
    WHERE a.split = 'test'
)
SELECT outcome, count(*) AS n_docs, sum(count(*)) OVER () AS n_test,
       round(100.0 * count(*) / sum(count(*)) OVER (), 2) AS pct_of_test
FROM outcome
GROUP BY outcome
ORDER BY outcome;
