-- Qué calcula: columnas y tipos reales de los dos ficheros Parquet descargados.
-- Por qué: no se presupone el esquema; se comprueba antes de preparar los datos.
-- Subpregunta: SQ1 (estructura del dataset).
-- Precauciones: se lee el Parquet original, no la base preparada.
SELECT 'train' AS split, column_name, column_type
FROM (DESCRIBE SELECT * FROM 'data/raw/dbpedia_14/train-00000-of-00001.parquet')
UNION ALL
SELECT 'test', column_name, column_type
FROM (DESCRIBE SELECT * FROM 'data/raw/dbpedia_14/test-00000-of-00001.parquet')
ORDER BY split, column_name;
