---
name: dbpedia-dataset
description: Estructura, calidad y trampas del dataset fancyzhx/dbpedia_14 en data/analysis.duckdb (tablas articles, categories, article_features; vistas articles_full, doc_words, keyword_scores_train). Úsala SIEMPRE antes de escribir una consulta o una cifra sobre DBpedia-14, sus 14 categorías, títulos, longitudes, años o vocabulario.
---

# Dataset DBpedia-14 (`fancyzhx/dbpedia_14`)

Una fila = el resumen (abstract recortado) de un artículo de DBpedia 2014, con su categoría.
Revisión fijada: `9abd46cf7fc8b4c64290f26993c540b92aa145ac`. Licencia CC BY-SA 3.0.
Textos en inglés con nombres propios en otros alfabetos.

## Cifras de referencia (comprobadas; si tu cálculo no coincide, revisa tu cálculo)
| Dato | Valor | Fuente |
|---|---|---|
| Filas train / test | 560.000 / 70.000 | `results/inspect/i02_raw_profile.csv` |
| Por categoría train / test | 40.000 / 5.000 exactos | `results/inspect/i03_raw_label_counts.csv` |
| Nulos o vacíos en label, title, content | 0 | `i02` |
| Títulos distintos en train | 560.000 (todos únicos) | `i02` |
| Contenidos distintos en train | 559.879 (95 grupos repetidos, 216 filas) | `i02`, `explore/e03` |
| Contenidos de test presentes en train | 17 (misma etiqueta) | `analysis/q1b` |
| Textos de train < 500 caracteres | 99,54 % | `explore/e01` (cum_pct_up_to_bin) |

## Esquema
Parquet original (`data/raw/dbpedia_14/{train,test}-00000-of-00001.parquet`):
`label BIGINT` (0-13), `title VARCHAR`, `content VARCHAR`.

Base DuckDB (`data/analysis.duckdb`, se abre en solo lectura):
| Objeto | Columnas clave | Notas |
|---|---|---|
| `articles` | `article_id` (1-630000), `split` ('train'/'test'), `row_in_file`, `label`, `title`, `content` | Texto sin tocar. train = ids 1-560000. |
| `categories` | `label`, `category` | 0 Company, 1 EducationalInstitution, 2 Artist, 3 Athlete, 4 OfficeHolder, 5 MeanOfTransportation, 6 Building, 7 NaturalPlace, 8 Village, 9 Animal, 10 Plant, 11 Album, 12 Film, 13 WrittenWork |
| `article_features` | `n_chars`, `n_words`, `has_leading_space`, `has_comma`, `has_glued_sentence`, `is_fragment`, `has_non_ascii`, `title_disambiguator`, `n_year_mentions`, `first_year`, `has_definition` | Definiciones en `queries/prepare/03_create_article_features.sql` |
| `articles_full` (vista) | todo lo anterior unido | La más cómoda para analizar |
| `doc_words` (vista) | `article_id`, `split`, `label`, `word` | Pares DISTINTOS; palabra = `[a-z]{3,}` en minúsculas. ~17,4 M filas: filtra por `split` y `word` |
| `keyword_scores_train` (vista) | `word`, `label`, `tp`, `docs_with_word`, `precision`, `recall`, `f1`, `rank` | Regla de una palabra evaluada en train |

## Trampas conocidas (cada una ha producido o puede producir una conclusión falsa)
1. **Etiquetas 0-13, no 1-14.** La ficha del dataset dice 1-14. Usa `categories`.
2. **Splits mezclados.** `articles` tiene train y test. Filtra siempre `split`.
3. **Espacio inicial.** El 100 % de `content` empieza por espacio. Usa `n_chars`, no `length(content)`.
4. **Sin comas ni comillas.** 4 textos con coma y 0 con comillas en train. No midas listas ni citas.
5. **Frases pegadas y abreviaturas.** 107.718 textos de train (19,2 %) con «a.B»; 1.451 textos
   < 40 caracteres cortados en una abreviatura (« Dr.», « H.»). No cuentes frases por puntos.
6. **Longitud recortada a ~500 caracteres.** La longitud mide el resumen recortado, no el artículo.
   Animal tiene textos de hasta 13.560 caracteres (listas taxonómicas): usa cuartiles, no la media.
7. **Duplicados que no son errores.** 95 contenidos repetidos en train son entidades distintas con
   el mismo texto (136 de las 216 filas son NaturalPlace: ríos y lagos homónimos).
8. **Train y test no son disjuntos del todo:** 17 contenidos de test están en train.
9. **Año ≠ fecha de la entidad.** `first_year` es el primer número 1000-2029 del texto. En Village
   17.558 de 22.203 textos con año dicen «census». En personas suele ser el nacimiento.
10. **Desambiguador ≠ categoría.** `title_disambiguator` es el último paréntesis del título; a veces
    es parte del nombre («(And So Can You!)») o un lugar («(Texas)») que se reparte entre categorías.
11. **No ASCII frecuente y desigual:** del 11,4 % (Animal) al 81,9 % (Village). `doc_words` corta las
    palabras en las letras acentuadas («café» → «caf»).
12. **Posibles etiquetas dudosas.** En la muestra manual (n = 30) aparecen «Adulis» (un yacimiento)
    como Animal y «Mirfield Show» (una feria) como Company. No se ha medido su frecuencia global.

## Reglas para consultar
- Conecta en solo lectura: `duckdb.connect('data/analysis.duckdb', read_only=True)` o el MCP `duckdb`.
- Filtra `split`; agrupa por `label, category`; ordena con `ORDER BY` completo (incluye desempates).
- Porcentajes: `round(100.0 * count(*) FILTER (WHERE ...) / count(*), 2)` y muestra también el n.
- Para unicidad: `count(DISTINCT content)`; para vocabulario: `doc_words`, nunca `LIKE '%x%'`.
- Antes de dar una cifra nueva, contrástala con la tabla de referencia de arriba.
