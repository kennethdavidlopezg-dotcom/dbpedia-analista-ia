-- Qué calcula: contraste de rasgos y resultados con fórmulas alternativas en SQL.
--   * n_words: string_split frente a "espacios + 1".
--   * año: first_year no nulo frente a n_year_mentions > 0 (dos funciones distintas).
--   * SQ5: tp y activaciones de q5b recalculados con una regex sobre el texto (sin la vista doc_words).
-- Por qué: si dos caminos distintos dan cifras distintas, una de las dos definiciones está mal.
-- Subpregunta: SQ2, SQ4, SQ5.
-- Precauciones: la regex de SQ5 replica la tokenización de doc_words: palabra rodeada de algo
--   que no es una letra a-z (o inicio/fin del texto), sobre el texto en minúsculas.
WITH rules AS (
    SELECT label, word FROM keyword_scores_train WHERE rank = 1
),
regex_tp AS (
    SELECT sum(tp) || ' tp / ' || sum(hits) || ' activaciones' AS tp FROM (
        SELECT r.label, count(*) FILTER (WHERE a.label = r.label) AS tp, count(*) AS hits
        FROM rules r
        JOIN articles a ON a.split = 'test'
            AND regexp_matches(lower(a.content), '(^|[^a-z])' || r.word || '([^a-z]|$)')
        GROUP BY r.label
    )
),
view_tp AS (
    SELECT sum(tp) || ' tp / ' || sum(hits) || ' activaciones' AS tp FROM (
        SELECT r.label, count(*) FILTER (WHERE d.label = r.label) AS tp, count(*) AS hits
        FROM rules r JOIN doc_words d ON d.word = r.word AND d.split = 'test'
        GROUP BY r.label
    )
)
SELECT 'c04_words_two_ways' AS check_id, 'n_words distinto entre string_split y espacios+1' AS description,
       '0' AS expected,
       count(*)::VARCHAR AS observed, count(*) = 0 AS passed
FROM articles_full
WHERE n_words <> length(trim(regexp_replace(content, '\s+', ' ', 'g')))
                 - length(replace(trim(regexp_replace(content, '\s+', ' ', 'g')), ' ', '')) + 1
UNION ALL
SELECT 'c04_year_two_ways', 'discrepancias entre first_year y n_year_mentions', '0',
       count(*)::VARCHAR, count(*) = 0
FROM articles_full
WHERE (first_year IS NOT NULL) <> (n_year_mentions > 0)
UNION ALL
SELECT 'c04_q5_tp_regex_vs_view', 'tp y activaciones (tp+fp) de las 14 reglas en test: regex sobre texto vs. doc_words',
       (SELECT tp FROM regex_tp)::VARCHAR, (SELECT tp FROM view_tp)::VARCHAR,
       (SELECT tp FROM regex_tp) = (SELECT tp FROM view_tp)
ORDER BY check_id;
