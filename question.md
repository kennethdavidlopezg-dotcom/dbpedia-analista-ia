# Pregunta de investigación

**Dataset:** `fancyzhx/dbpedia_14` (Hugging Face, revisión `9abd46cf7fc8b4c64290f26993c540b92aa145ac`).
Resúmenes en inglés de artículos de DBpedia 2014, clasificados en 14 categorías. Columnas reales
(comprobadas en `results/inspect/i01_schema.csv`): `label` (BIGINT, 0-13), `title` (VARCHAR) y
`content` (VARCHAR).

## Pregunta principal

> **¿Qué rasgos textuales medibles distinguen a las 14 categorías de DBpedia-14 y hasta qué punto
> basta una regla léxica de una sola palabra, elegida únicamente con los datos de entrenamiento,
> para reconocer cada categoría en el conjunto de test?**

No se responde con un recuento: exige comprobar antes la calidad de los datos, comparar
distribuciones entre categorías y evaluar una regla en datos que no se usaron para elegirla.

## Subpreguntas

| Id | Subpregunta | Campos | Consultas |
|---|---|---|---|
| SQ1 | **Calidad e integridad.** ¿Cumple el dataset el diseño declarado (14 × 40.000 en train y 14 × 5.000 en test, sin nulos)? ¿Qué duplicados, solapamiento entre train y test y artefactos del texto tiene, y se concentran en alguna categoría? | `label`, `title`, `content` | `inspect/i02`, `i03`, `explore/e02`, `e03`, `analysis/q1a`, `q1b` |
| SQ2 | **Longitud.** ¿Cómo varía la longitud del resumen (caracteres y palabras) entre categorías, teniendo en cuenta el recorte de los textos, y qué categorías tienen valores anómalos? | `content` | `explore/e01`, `analysis/q2a`, `q2b` |
| SQ3 | **Forma de nombrar y definir.** ¿Qué parte de cada categoría lleva un desambiguador en el título (`(film)`, `(album)`...) y abre con una frase definitoria («X is a ...»)? ¿Hasta qué punto un desambiguador identifica por sí solo la categoría? | `title`, `content` | `analysis/q3a`, `q3b` |
| SQ4 | **Referencias temporales.** ¿Qué proporción de cada categoría menciona un año, y cómo se distribuye el primer año mencionado? | `content` | `analysis/q4` |
| SQ5 | **Separabilidad léxica.** ¿Qué palabra separa mejor cada categoría en train (F1) y cuánto rinden esas 14 reglas en test, por separado y combinadas? | `label`, `content` | `analysis/q5a`, `q5b`, `q5c` |

Relación entre subpreguntas: SQ1 decide qué medidas son válidas (p. ej. no hay comas, así que no se
pueden contar cláusulas; hay frases pegadas, así que no se pueden contar frases). SQ2-SQ4 describen
diferencias estructurales; SQ5 comprueba si las diferencias de vocabulario bastan para clasificar.

## Comprobación de viabilidad (hecha antes de fijar la pregunta)

- Los tres campos existen y no tienen nulos (`results/inspect/i02_raw_profile.csv`).
- Las 14 etiquetas tienen exactamente 40.000 / 5.000 filas (`results/inspect/i03_raw_label_counts.csv`).
- El dataset trae dos splits, lo que permite elegir reglas en train y evaluarlas en test (SQ5).
- **Descartado:** el «sustantivo núcleo» de la frase definitoria. Una prueba con regex dio frases vacías
  o cortadas en muchos casos; sin un analizador sintáctico no es fiable y no se usa.
- **Fuera de alcance:** no hay fechas de publicación, autores, popularidad ni enlaces. No se puede
  estudiar la evolución temporal del dataset ni nada sobre los artículos completos de Wikipedia.
