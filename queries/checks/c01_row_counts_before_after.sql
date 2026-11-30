-- Qué calcula: filas por split en el Parquet original (antes), en la tabla `articles` y en
--   `article_features` (después), frente a la cifra declarada en la ficha del dataset.
-- Por qué: demuestra que la preparación no pierde ni duplica filas.
-- Subpregunta: SQ1 (y base de todas las demás).
-- Precauciones: lee el Parquet por ruta relativa: se ejecuta desde la raíz del repositorio.
WITH raw AS (
    SELECT 'train' AS split, count(*) AS n FROM 'data/raw/dbpedia_14/train-00000-of-00001.parquet'
    UNION ALL
    SELECT 'test', count(*) FROM 'data/raw/dbpedia_14/test-00000-of-00001.parquet'
),
declared AS (
    SELECT * FROM (VALUES ('train', 560000), ('test', 70000)) AS t(split, n)
),
tab AS (
    SELECT split, count(*) AS n FROM articles GROUP BY split
),
feat AS (
    SELECT a.split, count(*) AS n FROM article_features f JOIN articles a USING (article_id) GROUP BY a.split
)
SELECT
    'c01_' || d.split AS check_id,
    'filas declaradas = Parquet = articles = article_features (' || d.split || ')' AS description,
    d.n AS expected,
    r.n || ' / ' || t.n || ' / ' || f.n AS observed,
    d.n = r.n AND r.n = t.n AND t.n = f.n AS passed
FROM declared d
JOIN raw r USING (split)
JOIN tab t USING (split)
JOIN feat f USING (split)
ORDER BY check_id;
