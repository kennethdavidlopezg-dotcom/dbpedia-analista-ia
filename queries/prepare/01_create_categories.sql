-- Qué calcula: tabla de correspondencia label -> nombre de categoría.
-- Por qué: el Parquet solo guarda `label` como entero (BIGINT 0-13). Los nombres proceden de
--   la metadata ClassLabel del dataset en Hugging Face (endpoint /info, revisión fijada en common.py).
-- Subpregunta: todas (permite leer los resultados por nombre).
-- Precauciones: la ficha del dataset dice "class index 1 to 14", pero los datos reales usan 0-13.
--   El orden de esta lista es el de ClassLabel (índice 0 = Company). checks/c02 comprueba que
--   no quedan etiquetas sin nombre y explore/e05 muestra ejemplos por etiqueta para revisarlo a mano.
CREATE TABLE categories AS
SELECT * FROM (VALUES
    (0, 'Company'), (1, 'EducationalInstitution'), (2, 'Artist'), (3, 'Athlete'),
    (4, 'OfficeHolder'), (5, 'MeanOfTransportation'), (6, 'Building'), (7, 'NaturalPlace'),
    (8, 'Village'), (9, 'Animal'), (10, 'Plant'), (11, 'Album'), (12, 'Film'), (13, 'WrittenWork')
) AS t(label, category);
