-- Qué calcula: número de filas por etiqueta en cada split del Parquet original.
-- Por qué: la ficha declara 40.000 (train) y 5.000 (test) por clase; se comprueba con los datos.
-- Subpregunta: SQ1.
-- Precauciones: la ficha habla de índices 1-14; aquí se ve el rango real.
WITH raw AS (
    SELECT 'train' AS split, label FROM 'data/raw/dbpedia_14/train-00000-of-00001.parquet'
    UNION ALL
    SELECT 'test', label FROM 'data/raw/dbpedia_14/test-00000-of-00001.parquet'
)
SELECT split, label, count(*) AS n_rows
FROM raw
GROUP BY split, label
ORDER BY split, label;
