-- Qué calcula: para cada categoría, las 5 palabras del contenido con mayor F1 como regla
--   "el documento contiene la palabra => es de esta categoría", calculado SOLO en train
--   (vista keyword_scores_train, definida en prepare/04).
-- Por qué: mide cuánto vocabulario exclusivo tiene cada categoría y fija la regla (rank = 1)
--   que q5b y q5c evalúan en test, sin mirar test para elegirla.
-- Subpregunta: SQ5.
-- Precauciones: se cuentan DOCUMENTOS, no apariciones. tp = docs de la categoría con la palabra;
--   docs_with_word = denominador de la precisión; el de recall es 40.000 (n de la categoría).
SELECT k.label, c.category, k.rank, k.word, k.tp, k.docs_with_word,
       round(k.precision, 4) AS precision, round(k.recall, 4) AS recall, round(k.f1, 4) AS f1
FROM keyword_scores_train k
JOIN categories c USING (label)
WHERE k.rank <= 5
ORDER BY k.label, k.rank;
