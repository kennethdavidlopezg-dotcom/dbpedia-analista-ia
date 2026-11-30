---
name: analisis-metodo
description: Método operativo para comparar categorías de texto en DBpedia-14 con DuckDB (distribuciones, valores anómalos, reglas léxicas train/test), validar cada cifra de forma independiente y redactar conclusiones respaldadas por results/. Úsala al crear o modificar una consulta en queries/, al interpretar resultados o al escribir report.md.
---

# Método de análisis comparativo y verificación

## Flujo obligatorio (en este orden)
1. **Sitúa la consulta en una subpregunta** de `question.md` (SQ1-SQ5). Si no encaja en ninguna,
   no la añadas: no se calculan estadísticas de relleno.
2. **Escribe el SQL en `queries/<paso>/<id>_<nombre>.sql`** con esta cabecera:
   ```sql
   -- Qué calcula: ...
   -- Por qué: ...
   -- Subpregunta: SQn
   -- Precauciones: denominadores, filtros, limitaciones
   ```
   Una sola sentencia `SELECT`, con `ORDER BY` completo y números redondeados en el SQL.
   Pasos: `explore` (perfil general), `analysis` (respuestas), `checks` (controles).
3. **Ejecuta con el script del paso**, nunca a mano: `uv run scripts/run_analysis.py`
   (o `explore.py`). El CSV queda en `results/<paso>/` y su huella en `run_log.json`.
4. **Valida**: `uv run scripts/validate.py`. Si añades una cifra clave, añade también su
   recálculo en `scripts/validate.py` (Python + pyarrow, sin DuckDB).
5. **Exporta**: `uv run scripts/export_results.py`; antes de entregar,
   `uv run scripts/export_results.py --check` debe decir `REPRODUCIBLE`.
6. **Solo entonces** escribe la cifra en `report.md`, citando el CSV.

## Plantillas SQL
Comparación de una distribución entre categorías (cuartiles, no media):
```sql
SELECT label, category, count(*) AS n,
       round(quantile_cont(n_chars, 0.25), 1) AS p25,
       round(quantile_cont(n_chars, 0.50), 1) AS median,
       round(quantile_cont(n_chars, 0.75), 1) AS p75
FROM articles_full WHERE split = 'train'
GROUP BY label, category ORDER BY label;
```
Proporción con denominador explícito:
```sql
SELECT label, category, count(*) AS n,
       count(*) FILTER (WHERE has_definition) AS n_yes,
       round(100.0 * count(*) FILTER (WHERE has_definition) / count(*), 2) AS pct_yes
FROM articles_full WHERE split = 'train' GROUP BY label, category ORDER BY label;
```
Valores anómalos: regla de Tukey por categoría (`P25 - 1,5·IQR`, `P75 + 1,5·IQR`), ver `q2b`.
Estadísticos solo de un subconjunto (p. ej. textos con año): calcula `count(first_year)` y dilo:
el denominador es ese n, no el de la categoría.
Regla léxica: elegir en train (`keyword_scores_train`, `rank = 1`) y evaluar en test (`q5b`);
el clasificador combinado (`q5c`) cuenta ambiguos y sin regla como fallos, no los descarta.

## Validaciones necesarias para cada cifra importante
| Tipo de cifra | Comprobación |
|---|---|
| Totales | suma por categorías = total del split (560.000 / 70.000) |
| Porcentajes | numerador / denominador recalculado; suma ≈ 100 cuando son partes de un todo |
| Rasgos derivados (regex) | recálculo en Python con la misma definición (`re.ASCII` para imitar RE2) y muestra manual `c05` |
| Antes / después de preparar | `checks/c01` (filas) y `c03` (texto idéntico fila a fila) |
| Resultados de SQ5 | fórmula alternativa sin `doc_words` (`checks/c04`) y recálculo en Python |
| Integridad de results/ | `export_results.py` falla si un CSV no coincide con su consulta |

## Interpretación
- Una diferencia entre categorías solo se afirma si se mantiene en test (n = 5.000 por categoría,
  columnas de `q2a` con `split = 'test'`). Si no se comprobó, dilo.
- Describe asociaciones: «los textos de Film mencionan un año con más frecuencia», nunca «ser una
  película causa...». El dataset no tiene variables que permitan inferir causas.
- La longitud mide un resumen recortado; el año es el primer año mencionado; la regla léxica mide
  vocabulario, no comprensión. Escribe siempre la definición junto a la cifra.
- La muestra manual (n = 30) sirve para detectar errores de definición; no la uses para estimar
  porcentajes del conjunto.

## Errores frecuentes y cómo evitarlos
1. **Porcentaje sin denominador** → escribe «X de N (p %)».
2. **Mezclar splits** → `WHERE split = 'train'` salvo en evaluación o en estabilidad.
3. **Elegir la regla mirando test** → la selección solo usa `keyword_scores_train`.
4. **Usar la media en distribuciones con cola** → mediana y cuartiles.
5. **Contar apariciones en vez de documentos** → `doc_words`.
6. **Editar un CSV a mano** → prohibido; `export_results.py` lo detecta.
7. **Escapes en regex al generar SQL desde Python**: `'\\b'` dentro de un string normal de Python
   se convierte en un carácter de retroceso. Escribe el SQL en el `.sql`, no lo generes.
8. **Redondeo distinto entre motores**: DuckDB redondea 96,645 a 96,65 y Python a 96,64. Compara
   porcentajes con tolerancia de una centésima.

## Cómo escribir una conclusión
Cada afirmación del informe sigue: **cifra (n, denominador) → fichero de `results/` → cómo se
comprobó → limitación aplicable**. Si falta alguna de las cuatro partes, la afirmación no se escribe.
