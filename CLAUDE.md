# Proyecto: analista de Big Data con IA sobre DBpedia-14

## Contexto
- Datos: `data/analysis.duckdb` (creado por `scripts/prepare_data.py`). Origen: Hugging Face
  `fancyzhx/dbpedia_14`, revisión fijada en `scripts/common.py`. Licencia CC BY-SA 3.0.
- Tablas: `articles` (630.000 filas: 560.000 train + 70.000 test; textos sin modificar),
  `categories` (14), `article_features` (rasgos derivados). Vistas: `articles_full`, `doc_words`,
  `keyword_scores_train`.
- Pregunta de investigación: `question.md`. Informe: `report.md`.
- Ejecuta Python siempre con `uv run`. No instales paquetes ni cambies `pyproject.toml` sin motivo.
- Skills del proyecto: `dbpedia-dataset` (qué hay en los datos y sus trampas) y
  `analisis-metodo` (cómo analizar, validar y escribir conclusiones). Cárgalas antes de analizar.

## Reglas del proyecto

### 1. Filtra siempre por `split`
- **Regla:** toda consulta descriptiva usa `WHERE split = 'train'` (n = 40.000 por categoría);
  `test` solo se usa para evaluar reglas elegidas en train (SQ5) o para comprobar estabilidad.
- **Motivo:** `articles` contiene los dos splits juntos.
- **Problema que evita:** mezclar splits da n = 45.000 por categoría y contamina la evaluación
  de SQ5 con los mismos datos que sirvieron para elegir la regla.

### 2. El texto no tiene comas ni comillas: no cuentes cláusulas, listas ni citas
- **Regla:** no uses `,` ni `"` como separador ni como señal de nada en `content` o `title`.
- **Motivo:** en train solo 4 de 560.000 textos tienen una coma y 0 tienen comillas dobles
  (`results/explore/e02_text_artifacts.csv`). Se eliminaron al construir el dataset.
- **Problema que evita:** concluir que una categoría «usa menos enumeraciones» cuando el
  carácter simplemente no existe; también romper un CSV casero al partir por comas.

### 3. No cuentes frases separando por puntos
- **Regla:** no midas «número de frases» ni la «primera frase» con `split('.')`.
- **Motivo:** 107.718 textos de train (19,2 %) tienen frases pegadas sin espacio («ERA.The»)
  y hay abreviaturas con punto («Dr.», «J.», «Inc.»); 1.451 textos tienen menos de 40 caracteres
  porque el texto se cortó en una abreviatura (« Dr.»).
- **Problema que evita:** recuentos de frases inflados o deflactados de forma desigual entre
  categorías (el porcentaje de frases pegadas varía del 13,0 % en Album al 24,9 % en Building).

### 4. La longitud está recortada: compárala con cuartiles y dilo
- **Regla:** describe la longitud con mediana y cuartiles (`quantile_cont`) y avisa siempre de que
  el 99,54 % de los textos de train tiene menos de 500 caracteres. Mide sobre el texto limpio
  (espacios colapsados + `trim`), que es `article_features.n_chars`.
- **Motivo:** el histograma (`results/explore/e01_length_histogram.csv`) cae de 65.426 textos
  en el tramo 450-499 a 839 en 500-549: los resúmenes se recortaron. Además, el 100 % de los
  `content` empieza con un espacio.
- **Problema que evita:** afirmar que «los artículos de X son más largos» cuando solo se mide un
  resumen truncado; y sumar 1 carácter falso a cada texto si se usa `length(content)`.

### 5. Distingue filas de textos únicos y no supongas que train y test son disjuntos
- **Regla:** cuando importe la unicidad, cuenta `count(DISTINCT content)` además de `count(*)`;
  cita los 17 textos de test presentes en train al evaluar en test.
- **Motivo:** en train hay 95 contenidos repetidos que ocupan 216 filas (misma etiqueta; p. ej. ríos
  homónimos con el mismo resumen) y 17 contenidos de test aparecen también en train
  (`results/analysis/q1b_train_test_overlap.csv`). Los títulos sí son todos únicos.
- **Problema que evita:** tratar 560.000 filas como 560.000 textos distintos y presentar la
  evaluación en test como totalmente limpia.

### 6. Las etiquetas van de 0 a 13 y su nombre sale de `categories`
- **Regla:** une con `categories` (o usa `articles_full`) para mostrar nombres; nunca escribas a
  mano qué número es cada categoría.
- **Motivo:** la ficha del dataset dice «class index 1 to 14», pero los datos reales usan 0-13
  (`results/inspect/i02_raw_profile.csv`).
- **Problema que evita:** desplazar todas las categorías una posición (llamar «Company» a
  EducationalInstitution) y que todas las conclusiones por categoría queden mal atribuidas.

### 7. Cuenta documentos, no apariciones, y usa límites de palabra
- **Regla:** para el vocabulario usa la vista `doc_words` (pares artículo-palabra DISTINTOS);
  nunca `LIKE '%palabra%'`.
- **Motivo:** una palabra repetida en un texto no lo hace «más» de una categoría, y
  `LIKE '%film%'` también encuentra «filmed», «filmography» o «microfilm».
- **Problema que evita:** precisiones y coberturas falsas en SQ5.

### 8. Un año en el texto no es la fecha de la entidad
- **Regla:** al hablar de `first_year`, di que es «el primer año mencionado» y nunca «la fecha
  de creación/fundación».
- **Motivo:** en Village, 17.558 de los 22.203 textos con año contienen «census» (el año es el
  del censo, sobre todo 2006); en personas suele ser el nacimiento; en la muestra manual hay
  casos en que el año es de otra entidad (`results/checks/c05_manual_sample.csv`).
- **Problema que evita:** afirmar que «los pueblos son de 2006» o comparar «antigüedad» entre
  categorías.

## Reglas de trabajo
- Abre la base en solo lectura (`read_only=True` o el MCP `duckdb`). Solo `prepare_data.py` escribe.
- Agrega en DuckDB y trae a Python solo resultados; no cargues 560.000 textos en pandas.
- Con cada cifra da su n y el denominador de cada porcentaje.
- Toda consulta final va en `queries/<paso>/`, con la cabecera `Qué calcula / Por qué /
  Subpregunta / Precauciones` y `ORDER BY` completo. Su CSV lo genera un script, nunca a mano.
- Tras cambiar una consulta: `run_analysis.py` → `validate.py` → `export_results.py`.
- No inventes cifras. Si algo no está en `results/`, di que no está comprobado.
- Correlación no es causalidad; una muestra (n = 30 en `c05`) no se extrapola al conjunto.
