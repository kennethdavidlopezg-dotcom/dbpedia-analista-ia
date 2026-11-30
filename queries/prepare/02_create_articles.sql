-- Qué calcula: tabla `articles` con los dos splits, una fila por fila de Parquet, SIN modificar
--   title ni content (los textos se guardan tal cual vienen).
-- Por qué: DuckDB es el motor de análisis y el servidor MCP necesita un fichero .duckdb.
-- Subpregunta: todas.
-- Precauciones: `article_id` es determinista: train 1-560000 y test 560001-630000, en el orden
--   físico de cada fichero (file_row_number). No se filtra ninguna fila: checks/c01 y c04 lo comprueban.
CREATE TABLE articles AS
WITH raw AS (
    SELECT 'train' AS split, 1 AS split_order, file_row_number, label, title, content
    FROM read_parquet('data/raw/dbpedia_14/train-00000-of-00001.parquet', file_row_number = true)
    UNION ALL
    SELECT 'test', 2, file_row_number, label, title, content
    FROM read_parquet('data/raw/dbpedia_14/test-00000-of-00001.parquet', file_row_number = true)
)
SELECT
    CAST(row_number() OVER (ORDER BY split_order, file_row_number) AS INTEGER) AS article_id,
    split,
    CAST(file_row_number AS INTEGER) AS row_in_file,
    CAST(label AS INTEGER) AS label,
    title,
    content
FROM raw;
