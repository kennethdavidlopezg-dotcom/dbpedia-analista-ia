-- Qué calcula: vistas de apoyo (no copian datos; se recalculan al consultarlas).
--   * articles_full: artículos + nombre de categoría + rasgos.
--   * doc_words: pares (artículo, palabra) DISTINTOS. Palabra = secuencia de >=3 letras a-z en
--     el contenido en minúsculas.
-- Por qué: SQ5 mide en cuántos DOCUMENTOS aparece una palabra, no cuántas veces se repite.
-- Subpregunta: SQ1-SQ4 (articles_full), SQ5 (doc_words).
-- Precauciones: las letras no ASCII (é, ü...) cortan la palabra ("café" -> "caf"); con los
--   textos en inglés es un efecto menor, pero hay que tenerlo en cuenta al leer palabras raras.
CREATE VIEW articles_full AS
SELECT a.article_id, a.split, a.label, c.category, a.title, a.content, f.* EXCLUDE (article_id)
FROM articles a
JOIN categories c USING (label)
JOIN article_features f USING (article_id);

CREATE VIEW doc_words AS
SELECT article_id, split, label, unnest(list_distinct(regexp_extract_all(lower(content), '[a-z]{3,}'))) AS word
FROM articles;

-- keyword_scores_train: para cada (palabra, etiqueta) con presencia en train, la regla
--   "el documento contiene la palabra => es de esta categoría" evaluada SOLO en train.
--   precision = docs de la categoría con la palabra / docs de train con la palabra;
--   recall = docs de la categoría con la palabra / docs de train de la categoría (40.000).
--   rank ordena por F1 descendente y, en empate, alfabéticamente (resultado determinista).
--   Se usa en q5a (top 5) y en q5b/q5c (rank = 1, la regla que se evalúa en test).
CREATE VIEW keyword_scores_train AS
WITH df AS (
    SELECT word, label, count(*) AS tp
    FROM doc_words
    WHERE split = 'train'
    GROUP BY word, label
),
class_size AS (
    SELECT label, count(*) AS n_class FROM articles WHERE split = 'train' GROUP BY label
),
scored AS (
    SELECT df.word, df.label, df.tp,
           sum(df.tp) OVER (PARTITION BY df.word) AS docs_with_word,
           df.tp / sum(df.tp) OVER (PARTITION BY df.word) AS precision,
           df.tp / cs.n_class AS recall
    FROM df JOIN class_size cs USING (label)
)
SELECT *, 2 * precision * recall / (precision + recall) AS f1,
       row_number() OVER (PARTITION BY label ORDER BY 2 * precision * recall / (precision + recall) DESC, word) AS rank
FROM scored;
