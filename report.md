# Informe: rasgos textuales y separabilidad léxica de las 14 categorías de DBpedia-14

> Todas las cifras proceden de ficheros de `results/` generados por las consultas de `queries/`.
> Junto a cada cifra se indica su n (o su denominador) y el fichero que la respalda. La relación
> completa consulta → resultado → subpregunta → fecha de ejecución → huella SHA-256 está en
> `results/manifest.json`. Salvo que se diga lo contrario, los datos son del **conjunto completo**
> del split indicado, no de una muestra.

## 1. Introducción y objetivo

El objetivo es analizar un dataset de cientos de miles de textos con un asistente de IA (Claude Code)
de forma fiable: la IA propone y escribe consultas SQL, pero ninguna cifra se acepta sin que un script
la haya calculado sobre los datos reales, la haya guardado en `results/` y otra comprobación
independiente la haya confirmado. El motor de análisis es DuckDB 1.5.6; el mismo fichero
`data/analysis.duckdb` se puede consultar desde Claude Code mediante el servidor MCP
`mcp-server-motherduck` 1.1.0 en modo de solo lectura.

## 2. Pregunta de investigación

**¿Qué rasgos textuales medibles distinguen a las 14 categorías de DBpedia-14 y hasta qué punto basta
una regla léxica de una sola palabra, elegida únicamente con los datos de entrenamiento, para reconocer
cada categoría en el conjunto de test?** (detalle y viabilidad en `question.md`)

- **SQ1.** Calidad e integridad: diseño declarado, duplicados, solapamiento train-test y artefactos.
- **SQ2.** Longitud del resumen por categoría y valores anómalos.
- **SQ3.** Desambiguadores en el título y frase definitoria inicial.
- **SQ4.** Referencias temporales (años mencionados).
- **SQ5.** Separabilidad léxica con reglas de una palabra (elegidas en train, evaluadas en test).

## 3. Descripción del dataset

`fancyzhx/dbpedia_14` (Hugging Face, revisión `9abd46cf7fc8b4c64290f26993c540b92aa145ac`, licencia
CC BY-SA 3.0). Según su ficha, se eligieron 14 clases no solapadas de la ontología de DBpedia 2014 y,
al azar, 40.000 ejemplos de entrenamiento y 5.000 de test por clase.

Estructura real (`results/inspect/i01_schema.csv`): dos ficheros Parquet con tres columnas,
`label` (BIGINT), `title` (VARCHAR) y `content` (VARCHAR). Perfil (`results/inspect/i02_raw_profile.csv`):

| Split | Filas | Nulos (label/title/content) | Etiquetas | Rango | Títulos distintos | Contenidos distintos |
|---|---|---|---|---|---|---|
| train | 560.000 | 0 / 0 / 0 | 14 | 0-13 | 560.000 | 559.879 |
| test | 70.000 | 0 / 0 / 0 | 14 | 0-13 | 70.000 | 70.000 |

Cada etiqueta tiene exactamente 40.000 filas en train y 5.000 en test
(`results/inspect/i03_raw_label_counts.csv`). **Discrepancia con la ficha:** la ficha dice «class
index 1 to 14», pero los datos usan 0-13. Los nombres se tomaron de la metadata `ClassLabel` del
dataset (`queries/prepare/01_create_categories.sql`) y se revisaron con ejemplos por etiqueta
(`results/explore/e04_label_examples.csv`: p. ej. etiqueta 11 → «A (Cass McCombs album)», etiqueta 12 →
«A (1965 film)»).

## 4. Metodología

1. **Descarga** con la revisión fijada (`scripts/download_data.py`).
2. **Inspección** del Parquet original antes de tocarlo (`scripts/inspect_raw.py`, `queries/inspect/`).
3. **Preparación** en DuckDB (`scripts/prepare_data.py`, `queries/prepare/`).
4. **Exploración** general (`scripts/explore.py`, `queries/explore/`).
5. **Análisis** por subpregunta (`scripts/run_analysis.py`, `queries/analysis/`).
6. **Validación** independiente (`scripts/validate.py`, `queries/checks/`).
7. **Exportación** del manifiesto y prueba de reproducibilidad (`scripts/export_results.py`).

Decisiones metodológicas:

- **Análisis descriptivo sobre train completo** (n = 40.000 por categoría). Test (n = 5.000 por
  categoría) se usa solo para (a) evaluar las reglas de SQ5, elegidas sin mirarlo, y (b) comprobar que
  las diferencias de longitud se mantienen.
- **Cuartiles en lugar de medias**, porque las longitudes tienen cola larga (§6.2).
- **Rasgos definidos una sola vez** en `queries/prepare/03_create_article_features.sql` y recalculados
  en Python con definiciones equivalentes para validarlos.
- **Documentos, no apariciones**, en SQ5: la vista `doc_words` contiene pares (artículo, palabra) distintos.
- **Regla léxica elegida por F1 en train**: para cada categoría, la palabra que maximiza el F1 de la
  regla «el texto contiene la palabra ⇒ es de esta categoría»; en empate, orden alfabético.
- **Sin modelo de IA para clasificar.** La pregunta mide cuánto se consigue con reglas transparentes;
  la IA se usa como asistente para escribir y revisar el análisis, no como fuente de cifras.

## 5. Preparación de los datos

`articles` contiene las 630.000 filas de los dos splits **sin modificar** title ni content, con un
`article_id` determinista (train 1-560.000, test 560.001-630.000, en el orden físico del fichero).
`article_features` añade rasgos derivados: `n_chars` y `n_words` sobre el texto limpio (espacios
colapsados + `trim`), indicadores de artefactos, desambiguador final del título, primer año
mencionado (número aislado 1000-2029) y presencia de frase definitoria («is/was/are/were a/an/the»
antes del primer punto).

Comprobación antes/después (`results/checks/c01_row_counts_before_after.csv`,
`c03_keys_nulls_unchanged.csv`): filas declaradas = Parquet = `articles` = `article_features`
(560.000 y 70.000); 0 `article_id` repetidos; y 0 de 630.000 filas con label, title o content
distinto del Parquet original. No se excluye ninguna fila en ninguna consulta (las sumas por
categoría coinciden con los totales, §8).

## 6. Análisis y resultados

### 6.1 SQ1 · Calidad e integridad

Artefactos en train (n = 560.000; `results/explore/e02_text_artifacts.csv`):

| Artefacto | Textos | % de 560.000 |
|---|---|---|
| `content` empieza con espacio | 560.000 | 100 |
| Contiene alguna coma | 4 | < 0,01 |
| Contiene comillas dobles (title o content) | 0 | 0 |
| Frase pegada «a.B» (p. ej. «ERA.The») | 107.718 | 19,24 |
| Fragmento de menos de 40 caracteres | 1.451 | 0,26 |
| Algún carácter no ASCII | 173.611 | 31,00 |
| Título con desambiguador final «(…)» | 88.958 | 15,89 |

Las comas y comillas se eliminaron al construir el dataset (la ficha describe un escapado con
comillas que en el Parquet ya no aparece). Los fragmentos son textos cortados: de los 20 textos más
cortos de train (`results/explore/e05_shortest_texts.csv`), 18 terminan en una abreviatura con punto
(«Dr.», «H.», «Hon.», «Earl R.») y 2 son residuos sin contenido («[[]]», «CLOSED»).

Por categoría (`results/analysis/q1a_quality_by_category.csv`, n = 40.000 cada una):

- Fragmentos: máximo en NaturalPlace, 640 (1,60 %), y Film, 221 (0,55 %); mínimo en
  EducationalInstitution, 9 (0,02 %).
- Frases pegadas: del 12,97 % (Album, 5.189) al 24,88 % (Building, 9.951).
- No ASCII: del 11,37 % (Animal, 4.547) al 81,92 % (Village, 32.767). En los ejemplos revisados
  de Village se debe a nombres en otros alfabetos y transliterados; no se ha medido por idioma.

Duplicados (`results/explore/e03_duplicate_content_groups.csv`): en train hay 95 contenidos repetidos
que ocupan 216 filas (121 filas «de más»; grupo máximo de 15) y **ninguno** tiene etiquetas distintas.
De esas 216 filas, 136 son NaturalPlace (`q1a`): son entidades distintas (títulos distintos) con el
mismo resumen, como «Ash Lake (Hubley)» y «Ash Lake (Wellington)». En test no hay contenidos repetidos
(70.000 distintos, `i02`).

Solapamiento train-test (`results/analysis/q1b_train_test_overlap.csv`): **17 artículos de test**
(de 70.000) tienen un contenido idéntico a uno de train (18 pares, porque uno coincide con dos
artículos de train); en los 17 la etiqueta coincide. Ningún título de test aparece en train.

### 6.2 SQ2 · Longitud del resumen

El histograma (`results/explore/e01_length_histogram.csv`) muestra un recorte: en train, 65.426 textos
están en el tramo 450-499 caracteres y solo 839 en 500-549; el **99,54 %** de los 560.000 textos tiene
menos de 500 caracteres (99,53 % de 70.000 en test). Por tanto, la longitud describe el resumen
recortado, no el artículo de Wikipedia.

Longitud en caracteres del texto limpio, train, n = 40.000 por categoría
(`results/analysis/q2a_length_by_category.csv`):

| Categoría | P25 | Mediana | P75 | Media | Mediana palabras | > 500 car. |
|---|---|---|---|---|---|---|
| Building | 241 | 358 | 432 | 333,5 | 59 | 128 |
| Company | 228 | 339 | 422 | 322,0 | 52 | 342 |
| MeanOfTransportation | 214 | 334 | 424 | 317,0 | 56 | 179 |
| EducationalInstitution | 218 | 333 | 422 | 318,2 | 52 | 306 |
| WrittenWork | 208 | 322 | 415 | 308,2 | 52 | 234 |
| OfficeHolder | 194 | 307 | 415 | 303,0 | 50 | 239 |
| Artist | 173 | 298 | 408 | 290,5 | 49 | 263 |
| Album | 150 | 265 | 385 | 269,4 | 46 | 114 |
| Film | 158 | 261 | 381 | 268,1 | 44 | 90 |
| Athlete | 154 | 247 | 377 | 266,3 | 41 | 192 |
| Village | 163 | 241 | 299,25 | 237,4 | 39 | 8 |
| NaturalPlace | 75 | 222 | 383 | 237,4 | 38 | 129 |
| Plant | 103 | 214 | 393 | 246,0 | 34 | 61 |
| Animal | 103 | 155 | 296 | 208,4 | 25 | 229 |

- La mediana va de 155 caracteres (Animal) a 358 (Building). Las cuatro medianas más altas son
  Building, Company, MeanOfTransportation y EducationalInstitution (333-358); las más bajas, Animal,
  Plant y NaturalPlace (155-222).
- Village es la más homogénea (rango intercuartílico 163-299,25; solo 8 de 40.000 superan 500).
- En Animal la media (208,4) supera claramente a la mediana (155): cola larga.
- **Estabilidad en test** (mismas columnas, `split = test`, n = 5.000): Animal sigue siendo la menor
  (mediana 151) y Building la mayor (359); la mayor diferencia de mediana entre splits de la tabla es
  WrittenWork (322 en train, 313 en test).

Valores anómalos (regla de Tukey por categoría, `results/analysis/q2b_length_outliers.csv`): no hay
anómalos por abajo en ninguna categoría (el límite inferior es negativo). Por arriba, el máximo es
Animal con 163 de 40.000 (0,41 %), con un texto de 13.560 caracteres (lista de especies de un género);
en el resto de categorías los anómalos no pasan del 0,21 % (Company, 82).

### 6.3 SQ3 · Desambiguador del título y frase definitoria

Train, n = 40.000 por categoría (`results/analysis/q3a_title_and_definition_by_category.csv`).
«Palabra final» = último fragmento del paréntesis final, en minúsculas («(1965 film)» → «film»);
su cuota usa como denominador los títulos con desambiguador de la categoría.

| Categoría | Títulos con desambiguador | Palabra final más frecuente (cuota) | Frase definitoria |
|---|---|---|---|
| MeanOfTransportation | 15.298 (38,24 %) | ship (2,46 %) | 33.669 (84,17 %) |
| Album | 13.992 (34,98 %) | album (87,81 %) | 35.795 (89,49 %) |
| Film | 12.703 (31,76 %) | film (97,65 %) | 37.997 (94,99 %) |
| NaturalPlace | 10.308 (25,77 %) | crater (12,42 %) | 36.091 (90,23 %) |
| WrittenWork | 8.352 (20,88 %) | novel (39,26 %) | 36.822 (92,06 %) |
| Building | 6.445 (16,11 %) | york (8,04 %) | 29.335 (73,34 %) |
| Athlete | 5.454 (13,64 %) | footballer (23,30 %) | 37.872 (94,68 %) |
| EducationalInstitution | 4.684 (11,71 %) | texas (7,05 %) | 32.110 (80,28 %) |
| Artist | 3.982 (9,96 %) | musician (23,03 %) | 35.236 (88,09 %) |
| OfficeHolder | 3.433 (8,58 %) | politician (69,97 %) | 29.656 (74,14 %) |
| Company | 2.084 (5,21 %) | company (29,17 %) | 30.390 (75,97 %) |
| Animal | 897 (2,24 %) | horse (35,01 %) | 39.027 (97,57 %) |
| Village | 842 (2,11 %) | district (12,95 %) | 39.730 (99,33 %) |
| Plant | 484 (1,21 %) | plant (51,65 %) | 37.135 (92,84 %) |

- Los desambiguadores son frecuentes en obras y vehículos y raros en seres vivos y pueblos.
  En MeanOfTransportation la palabra más frecuente cubre solo el 2,46 %: son sobre todo números
  de casco o de serie («USS Grady (DE-445)», `results/checks/c05_manual_sample.csv`).
- La frase definitoria es casi universal en Village (99,33 %) y Animal (97,57 %), y menos frecuente en
  Building (73,34 %), OfficeHolder (74,14 %) y Company (75,97 %). Parte de esa diferencia puede deberse
  a la heurística (abreviaturas con punto antes del verbo, §10), no solo al estilo.

Pureza de los desambiguadores (palabras con ≥ 100 títulos en train, 92 palabras;
`results/analysis/q3b_disambiguator_purity.csv`): «film» (12.411 títulos, 99,95 % Film), «album»
(12.286, 100 % Album), «novel» (3.279, 100 % WrittenWork) o «footballer» (1.271, 100 % Athlete)
identifican la categoría casi sin error. En cambio, los topónimos se reparten: «york» aparece en
717 títulos de 6 categorías (72,25 % Building) y «california» en 610 de 6 categorías (52,13 %
EducationalInstitution).

### 6.4 SQ4 · Referencias temporales

Train, n = 40.000 por categoría; los cuartiles del primer año usan solo los textos con año
(`results/analysis/q4_years_by_category.csv`).

| Categoría | Textos con año | Mediana 1.er año (P25-P75) | 1.er año > 2014 | Con año y «census» |
|---|---|---|---|---|
| Athlete | 38.658 (96,65 %) | 1977 (1950-1986) | 2 | 1 |
| Film | 38.392 (95,98 %) | 1985 (1956-2004) | 25 | 2 |
| OfficeHolder | 37.382 (93,46 %) | 1945 (1894-1963) | 4 | 22 |
| Artist | 34.652 (86,63 %) | 1953 (1920-1974) | 0 | 2 |
| Album | 33.536 (83,84 %) | 2000 (1987-2007) | 1 | 1 |
| WrittenWork | 30.069 (75,17 %) | 1987 (1953-2003) | 9 | 5 |
| MeanOfTransportation | 27.906 (69,77 %) | 1940 (1903-1969) | 60 | 1 |
| Building | 27.746 (69,36 %) | 1902 (1847-1967) | 38 | 12 |
| Company | 22.517 (56,29 %) | 1994 (1965-2005) | 15 | 6 |
| Village | 22.203 (55,51 %) | 2006 (2002-2006) | 2 | 17.558 |
| EducationalInstitution | 21.017 (52,54 %) | 1972 (1921-2003) | 17 | 204 |
| Animal | 7.301 (18,25 %) | 1923 (1887-1981) | 0 | 2 |
| NaturalPlace | 5.975 (14,94 %) | 1845 (1434-1955) | 37 | 14 |
| Plant | 3.933 (9,83 %) | 1899 (1800-1995) | 2 | 3 |

- Hay dos grupos claros: personas y obras mencionan un año en más del 75 % de los textos
  (máximo Athlete, 96,65 %); seres vivos y lugares naturales, en menos del 20 % (mínimo Plant, 9,83 %).
- **El primer año no es una fecha de la entidad.** En Village, 17.558 de los 22.203 textos con año
  contienen «census»: el valor 2006 es el año de un censo («At the 2006 census…»), no de fundación.
  En personas el primer año suele ser el nacimiento. En la muestra manual, 2 de los 18 textos con año
  dan el año de otra entidad (el astrónomo que da nombre a un cráter; la fusión de un municipio).
- Los primeros años posteriores a 2014 son pocos (máximo 60 de 27.906 en MeanOfTransportation) y
  pueden ser planes futuros o cifras que no son años; no se han clasificado uno a uno.
- Animal tiene mediana 1923 con n = 7.301. En la muestra manual, el año de un texto de Animal es el
  de la descripción de la especie («It was described by Hampson in 1898»); no se ha medido cuántos
  de los 7.301 casos son así.

### 6.5 SQ5 · Separabilidad léxica

Para cada categoría se eligió en train la palabra con mayor F1
(`results/analysis/q5a_keyword_candidates_train.csv`, top 5 por categoría) y se evaluó en test
(`results/analysis/q5b_keyword_rule_test_eval.csv`; precisión = tp / documentos de test con la palabra;
recall = tp / 5.000).

| Categoría | Palabra | F1 train | Precisión test | Recall test | F1 test |
|---|---|---|---|---|---|
| Village | village | 0,9373 | 0,8925 | 0,9896 | 0,9385 |
| Album | album | 0,9152 | 0,9367 | 0,8914 | 0,9135 |
| Film | film | 0,9010 | 0,8688 | 0,9350 | 0,9007 |
| EducationalInstitution | school | 0,7314 | 0,7651 | 0,6988 | 0,7304 |
| WrittenWork | published | 0,6580 | 0,8791 | 0,5162 | 0,6505 |
| OfficeHolder | politician | 0,6421 | 0,9764 | 0,4892 | 0,6518 |
| Plant | species | 0,6233 | 0,5607 | 0,7082 | 0,6259 |
| NaturalPlace | river | 0,6215 | 0,7871 | 0,5124 | 0,6207 |
| Building | historic | 0,6015 | 0,9577 | 0,4304 | 0,5939 |
| Animal | family | 0,5916 | 0,4982 | 0,7386 | 0,5951 |
| Company | company | 0,5821 | 0,6848 | 0,5132 | 0,5867 |
| Athlete | born | 0,5452 | 0,4169 | 0,8118 | 0,5509 |
| MeanOfTransportation | navy | 0,5509 | 0,9563 | 0,3854 | 0,5494 |
| Artist | born | 0,4001 | 0,2950 | 0,5744 | 0,3898 |

- El F1 de test es muy parecido al de train en las 14 categorías (diferencia absoluta máxima de
  0,0103, en Artist: 0,4001 frente a 0,3898): las reglas no están sobreajustadas a train.
- Tres categorías se reconocen bien con una sola palabra (F1 ≥ 0,90: Village, Album, Film).
- Hay reglas muy precisas pero de poca cobertura: «politician» acierta el 97,64 % de las veces que
  aparece, pero solo está en el 48,92 % de los textos de OfficeHolder.
- Artist y Athlete obtienen la misma palabra, «born», que no es exclusiva de ninguna: su precisión en
  test es 0,2950 y 0,4169. Las categorías de personas no se separan con una palabra.

Clasificador combinado con las 14 reglas sobre los 70.000 textos de test
(`results/analysis/q5c_keyword_classifier_test.csv`):

| Resultado | Textos | % de 70.000 |
|---|---|---|
| Una sola regla y acierta | 31.378 | 44,83 |
| Varias reglas (ambiguo) | 16.024 | 22,89 |
| Ninguna regla | 18.823 | 26,89 |
| Una sola regla y falla | 3.775 | 5,39 |

Solo el 44,83 % de los textos de test se clasifica bien con 14 palabras; cuando se activa una sola
regla, acierta en 31.378 de 35.153 casos (89,3 %; el denominador es la suma de las dos filas de
«una sola regla»).

## 7. Respuesta a cada subpregunta

- **SQ1.** El diseño declarado se cumple exactamente (14 × 40.000 y 14 × 5.000, 0 nulos), salvo la
  numeración de etiquetas (0-13, no 1-14). El texto tiene artefactos sistemáticos (sin comas ni
  comillas; espacio inicial en el 100 %; frases pegadas en el 19,24 %) que se reparten de forma
  desigual entre categorías. Los duplicados son escasos (216 filas de 560.000) y sin conflicto de
  etiqueta; hay 17 textos de test repetidos en train.
- **SQ2.** Las longitudes difieren de forma estable entre categorías (mediana de 155 a 358 caracteres,
  mismo orden en los extremos en test), dentro de un tope de ~500 caracteres que afecta a todas. Los
  valores anómalos son raros (≤ 0,41 %) y casi siempre listas taxonómicas en Animal.
- **SQ3.** Casi todas las categorías abren con una frase definitoria (73,34 %-99,33 %). Los
  desambiguadores son frecuentes en obras y vehículos y raros en seres vivos y pueblos; algunos
  («film», «album», «novel») identifican la categoría casi al 100 %, mientras que los topónimos no.
- **SQ4.** La mención de años separa dos grupos: personas y obras (> 75 %) frente a seres vivos y
  lugares naturales (< 20 %). El primer año mencionado tiene significados distintos según la categoría
  (censo, nacimiento, descripción de la especie) y no permite comparar «antigüedad».
- **SQ5.** Una palabra elegida en train basta para Village, Album y Film (F1 test ≥ 0,90), da
  resultados intermedios en el resto y falla en Artist y Athlete. Combinadas, las 14 reglas clasifican
  bien el 44,83 % de los textos de test; el resto queda ambiguo, sin regla o mal clasificado.

## 8. Validación y comprobación de resultados

Tres capas, todas reejecutables con `uv run scripts/validate.py` (resultado: «VALIDACIÓN CORRECTA»):

1. **Controles SQL** (`results/checks/c01`-`c04`, 12 controles, todos `passed = True`):
   filas antes/después de preparar; suma por etiquetas = total; 14 etiquetas con nombre y reparto
   exacto 40.000 / 5.000; claves únicas; texto idéntico al Parquet fila a fila; `n_words` por dos
   fórmulas; `first_year` frente a `n_year_mentions`; y tp y activaciones de las 14 reglas de SQ5
   calculados con una regex sobre el texto en lugar de `doc_words` (45.973 tp y 70.152 activaciones
   por ambos caminos, `c04_alternative_formulations.csv`).
2. **Recálculo independiente** (`results/checks/independent_checks.csv`, 310 comprobaciones, 0 fallos):
   el script lee los Parquet originales con **pyarrow**, sin DuckDB, y recalcula con Python (`re`,
   `statistics`) los recuentos por etiqueta, contenidos distintos, duplicados, solapamiento
   train-test, fragmentos y frases pegadas (q1a), n, medianas y textos > 500 de las 28 filas de q2a,
   desambiguadores y frases definitorias (q3a), textos con año, mediana del primer año y «census» (q4),
   tp/fp de las 14 reglas en test (q5b) y el reparto del clasificador (q5c). Además comprueba la
   aritmética de los CSV publicados: sumas de n = totales, porcentajes = numerador / denominador,
   P25 ≤ mediana ≤ P75 ≤ P90, tp + fn = 5.000, y que q5c suma 70.000 textos y 100 %.
3. **Muestra manual** (`results/checks/c05_manual_sample.csv`, n = 30 de train, orden por
   `hash(article_id, 42)`): revisada a mano. Los 18 años extraídos son años reales; 2 de ellos son de
   otra entidad; 2 textos son falsos negativos de frase definitoria por una abreviatura con punto
   («William J. McLane… was»); y 2 etiquetas parecen dudosas («Adulis», un yacimiento, etiquetado
   Animal; «Mirfield Show», una feria, etiquetada Company). Con n = 30 esto no permite estimar tasas
   de error del conjunto.

**Trazabilidad y reproducibilidad.** `scripts/export_results.py` genera `results/manifest.json`
(consulta, subpregunta, fecha, revisión del dataset, versión de DuckDB, huella SHA-256 de cada CSV) y
falla si un CSV no coincide con la huella registrada al generarlo o si la consulta cambió después.
Se probó modificando a mano una cifra de `q4` (22.203 → 22.204): el script respondió «el CSV no
coincide con el generado por su consulta». `export_results.py --check` reejecuta todas las consultas
y compara huellas: resultado «REPRODUCIBLE».

## 9. Errores detectados y correcciones realizadas

| # | Error detectado | Origen | Corrección | Comprobación |
|---|---|---|---|---|
| 1 | La ficha del dataset dice etiquetas 1-14 | Documentación del dataset | Se usan los valores reales 0-13 y la tabla `categories` | `i02` (rango 0-13), `c02_all_labels_named`, ejemplos `e04` |
| 2 | La extracción del «sustantivo núcleo» de la frase definitoria daba frases vacías o cortadas | Heurística de regex demasiado frágil | Se descartó el análisis; SQ3 usa rasgos bien definidos | Prueba exploratoria documentada en `question.md` |
| 3 | `q1b` tardaba ~115 s | JOIN con `OR` entre dos condiciones (sin hash join) | Dos JOIN de igualdad con `UNION` (0,1 s) | Mismas 18 parejas; Python confirma 17 textos de test y 0 títulos |
| 4 | Cuantiles con ruido de coma flotante (468,09999999999854) | `quantile_cont` interpola en coma flotante | Redondeo a 1 decimal en el SQL | Huellas estables en `--check` |
| 5 | 522 títulos con desambiguador quedaban con palabra final vacía en `q3b` | Regex `[a-z0-9-]+$` sin letras no ASCII ni signos | Regex `([^ ]+)$` | `q3b` pasa de 94 a 92 palabras con ≥ 100 títulos; sin palabra vacía |
| 6 | La columna «census» de `q4` daba 0 en todas las categorías, pese a ver textos «At the 2006 census» | Al editar el SQL desde Python, `'\\b'` se escribió como un carácter de retroceso invisible | Regex `\bcensus\b` corregida en el `.sql` y búsqueda de caracteres de control en todos los ficheros (0 restantes) | Village: 17.558; recálculo en Python coincide en las 14 categorías |
| 7 | `validate.py` marcó como fallo los porcentajes de q4 de Athlete y OfficeHolder | Redondeo distinto: DuckDB 96,645 → 96,65; Python → 96,64 (float binario) | Tolerancia de una centésima en las comprobaciones de porcentajes | Los numeradores y denominadores ya coincidían exactamente |
| 8 | Un control de `c04` (partición de q5c) era circular y no podía fallar | Diseño del control | Se eliminó y se sustituyó por la suma del CSV de q5c en Python | `sum_q5c_docs` = 70.000 |
| 9 | El borrador del informe decía que la mayor diferencia de F1 train-test era 0,0076 (Building y WrittenWork) | Cifra derivada calculada a ojo al redactar, no con un script | Se recalculó con un script sobre `q5a` y `q5b`: 0,0103 (Artist). También se rebajaron dos afirmaciones sin respaldo en `results/` (origen de los caracteres no ASCII y del año en Animal) | Texto actual de §6.5 y §6.1/§6.4 |

Ninguno de estos errores quedó en el informe: todas las cifras de este documento proceden de la
ejecución posterior a las correcciones y validada. El nº 9 muestra por qué las cifras derivadas
(diferencias, cocientes) también deben calcularse, no estimarse al escribir.

## 10. Limitaciones

- **Texto recortado y alterado:** el 99,54 % de los textos de train tiene menos de 500 caracteres; no
  hay comas ni comillas; hay frases pegadas y fragmentos. Las longitudes y patrones describen estos
  resúmenes, no los artículos de Wikipedia.
- **Heurísticas:** «año», «frase definitoria» y «desambiguador» se definen con regex. Se validó que el
  código hace lo que dice la definición (recálculo independiente), pero no que la definición capture
  siempre el concepto: hay falsos negativos (abreviaturas) y años de otras entidades (muestra manual).
- **Muestra manual pequeña** (n = 30): detecta tipos de error, no mide su frecuencia.
- **Etiquetas no auditadas:** las etiquetas vienen de la ontología de DBpedia 2014 y se aceptan como
  dadas; la muestra manual sugiere algún caso dudoso, sin poder cuantificarlo.
- **Equilibrio artificial:** 40.000 textos por categoría por diseño. Los porcentajes del conjunto
  (p. ej. el 31,00 % con caracteres no ASCII) dependen de ese equilibrio y no representan la
  composición real de DBpedia ni de Wikipedia.
- **Tokenización ASCII:** las palabras se forman con `[a-z]`; los nombres con acentos se parten.
- **Solapamiento train-test:** 17 de 70.000 textos de test están en train; su efecto máximo sobre SQ5
  es de 17 documentos.
- **Sin causalidad:** el dataset solo tiene título, texto y etiqueta. Las diferencias entre categorías
  son asociaciones descriptivas; no se pueden atribuir a una causa.
- **Sin pruebas de significación:** con 40.000 textos por categoría casi cualquier diferencia sería
  «significativa»; en su lugar se comprueba que las diferencias se mantienen en test.

## 11. Conclusiones

1. El dataset es estructuralmente limpio (sin nulos, equilibrado, títulos únicos) pero su texto está
   transformado (sin puntuación de citas ni comas, recortado a ~500 caracteres, con frases pegadas).
   Cualquier análisis de estilo o puntuación sobre él sería un análisis de esos artefactos.
2. Las categorías se diferencian en rasgos estructurales simples y estables entre splits: longitud
   (edificios, empresas, vehículos e instituciones educativas más largos; animales, plantas y lugares
   naturales más cortos), uso de desambiguadores (obras y
   vehículos) y mención de años (personas y obras frente a seres vivos y lugares naturales).
3. El vocabulario separa muy bien algunas categorías con una sola palabra (Village, Album, Film; F1 en
   test ≥ 0,90), pero no las de personas (Artist, Athlete). Con 14 palabras se clasifica bien el
   44,83 % de test: los rasgos superficiales explican una parte de la separación, no toda.
4. El proceso con IA fue fiable porque cada cifra pasó por SQL guardado, resultado generado por
   script, recálculo independiente y huella reproducible; nueve errores reales (§9) se detectaron así
   y se corrigieron antes de la versión final.
