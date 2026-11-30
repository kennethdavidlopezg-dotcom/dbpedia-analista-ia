# Tu analista de Big Data con IA · DBpedia-14

Análisis reproducible del dataset [`fancyzhx/dbpedia_14`](https://huggingface.co/datasets/fancyzhx/dbpedia_14)
(630.000 resúmenes de DBpedia en 14 categorías) con DuckDB, guiado por Claude Code y verificado
de forma independiente. Proyecto del seminario
[Big Data con IA](https://github.com/jgargal98/Seminario-BIGDATA-IA).

- Pregunta de investigación: [`question.md`](question.md)
- Informe final: [`report.md`](report.md)
- Reglas para Claude: [`CLAUDE.md`](CLAUDE.md) y las Skills de [`.claude/skills/`](.claude/skills/)

## 1. Requisitos previos

| Herramienta | Para qué | Instalación |
|---|---|---|
| Git | clonar el repositorio | <https://git-scm.com/downloads> |
| uv | Python 3.12 y dependencias (lo descarga solo) | <https://docs.astral.sh/uv/getting-started/installation/> |
| Claude Code | asistente con acceso al MCP (opcional para reproducir) | <https://code.claude.com/docs/en/setup> |

Espacio: ~0,6 GB (120 MB de datos originales, 140-165 MB de base DuckDB y el entorno de Python).
RAM: 8 GB (la validación independiente carga los textos de train en Python).

## 2. Instalación y entorno

```bash
git clone https://github.com/kennethdavidlopezg-dotcom/dbpedia-analista-ia.git
cd dbpedia-analista-ia
uv sync
```

`uv sync` instala Python 3.12 si falta y las versiones exactas de `uv.lock`:
`duckdb==1.5.6` (la misma versión que usa el servidor MCP), `huggingface-hub` (descarga) y
`pyarrow` (segundo lector de Parquet, solo para la validación independiente).

Todos los comandos se ejecutan **desde la raíz del repositorio**.

## 3. Descarga del dataset

```bash
uv run scripts/download_data.py
```

Descarga `train` (106 MB) y `test` (13 MB) en `data/raw/` desde una revisión fijada del repositorio
de Hugging Face, así que todo el mundo obtiene los mismos bytes. Si se corta, vuelve a ejecutarlo.
Opcional: `uv run hf auth login` para tener límites de descarga más altos.

## 4. Preparación de los datos

```bash
uv run scripts/inspect_raw.py     # perfil del Parquet original -> results/inspect/
uv run scripts/prepare_data.py    # crea data/analysis.duckdb con queries/prepare/*.sql
```

`prepare_data.py` reconstruye la base desde cero cada vez. Los textos se guardan sin modificar; los
rasgos derivados van en `article_features`. En Windows, cierra antes Claude Code si tiene el MCP
abierto: el servidor mantiene el fichero abierto y no se podría borrar.

## 5. Configuración del servidor MCP (DuckDB en solo lectura)

```bash
cp .mcp.json.example .mcp.json          # PowerShell: Copy-Item .mcp.json.example .mcp.json
claude                                  # abre Claude Code en la raíz del repositorio
```

Dentro de Claude Code, `/mcp` debe mostrar el servidor `duckdb` conectado. Herramientas disponibles
(comprobadas con un cliente MCP): `execute_query`, `list_databases`, `list_tables`, `list_columns`.

Qué hace la configuración:

- `uvx --python 3.12 mcp-server-motherduck@1.1.0`: versión fijada del servidor, que usa DuckDB 1.5.6.
- `--db-path data/analysis.duckdb`: ruta **relativa**; Claude Code arranca el servidor en la raíz del
  proyecto, así que funciona en cualquier equipo sin rutas personales.
- **Solo lectura:** el servidor abre los ficheros locales en solo lectura por defecto; solo escribiría
  con `--read-write`, que no se usa. Comprobado: `CREATE TABLE ...` devuelve
  *"Cannot execute statement of type CREATE ... attached in read-only mode"*.
- `--max-rows 200`: limita el tamaño de las respuestas para no gastar contexto.

Adaptación a otro entorno: si abres Claude Code desde otra carpeta, cambia `--db-path` por la ruta
de tu `data/analysis.duckdb` en **tu** `.mcp.json` (que está en `.gitignore` y no se sube). No hacen
falta credenciales ni tokens.

## 6. Ejecución de los análisis

```bash
uv run scripts/explore.py          # queries/explore/*.sql  -> results/explore/
uv run scripts/run_analysis.py     # queries/analysis/*.sql -> results/analysis/
```

Cada consulta es un fichero `.sql` con cabecera (qué calcula, por qué, subpregunta, precauciones) y
genera un CSV con el mismo nombre. Cada carpeta de resultados tiene un `run_log.json` con la fecha,
la revisión del dataset, la versión de DuckDB y la huella SHA-256 de cada CSV.

## 7. Verificación de resultados

```bash
uv run scripts/validate.py         # debe terminar con «VALIDACIÓN CORRECTA»
uv run scripts/export_results.py   # results/manifest.json (falla si un CSV fue editado a mano)
```

`validate.py` ejecuta los controles SQL de `queries/checks/`, recalcula en Python puro (pyarrow,
sin DuckDB) las cifras clave a partir de los Parquet originales (`results/checks/independent_checks.csv`)
y genera una muestra de 30 artículos para revisar a mano (`results/checks/c05_manual_sample.csv`).

## 8. Reproducción completa desde cero

```bash
uv sync
uv run scripts/download_data.py
uv run scripts/inspect_raw.py
uv run scripts/prepare_data.py
uv run scripts/explore.py
uv run scripts/run_analysis.py
uv run scripts/validate.py
uv run scripts/export_results.py --check
```

El último comando reejecuta todas las consultas y compara cada resultado con la huella de
`results/manifest.json` (la del autor). Debe terminar con **«REPRODUCIBLE»**.

Para comprobar los resultados entregados **sin sobrescribirlos**, basta con:

```bash
uv sync
uv run scripts/download_data.py
uv run scripts/prepare_data.py
uv run scripts/export_results.py --check
```

## Estructura

| Ruta | Contenido |
|---|---|
| `scripts/common.py` | rutas, revisión del dataset y ejecutor de consultas compartidos |
| `scripts/download_data.py` … `export_results.py` | los 7 pasos, en el orden de la sección 8 |
| `queries/inspect/` | perfil del Parquet original (antes de preparar) |
| `queries/prepare/` | creación de tablas y vistas de `data/analysis.duckdb` |
| `queries/explore/` | exploración general (longitudes, artefactos, duplicados) |
| `queries/analysis/` | una o más consultas por subpregunta (`q1a` … `q5c`) |
| `queries/checks/` | controles de validación en SQL |
| `results/` | CSV de cada consulta, `run_log.json`, comprobaciones y `manifest.json` |
| `data/` | datos descargados y base DuckDB (**no se sube**: está en `.gitignore`) |

## Problemas frecuentes

| Problema | Solución |
|---|---|
| `uv` o `claude` no se reconocen | Cierra la terminal y abre una nueva. |
| `[FALLO] No existe data/analysis.duckdb` | Ejecuta antes `download_data.py` y `prepare_data.py`. |
| `prepare_data.py` falla al borrar la base en Windows | Cierra Claude Code (el MCP tiene el fichero abierto) y repite. |
| `/mcp` muestra `duckdb` desconectado | Comprueba que existe `.mcp.json` y `data/analysis.duckdb`, y que abriste `claude` en la raíz. |
| `invalid peer certificate: UnknownIssuer` al arrancar `uvx` | Red con proxy o certificados propios: añade `--system-certs` a `uv`/`uvx` o define la variable `UV_SYSTEM_CERTS=1`. |
| Caracteres raros en la consola de Windows | Los scripts ya fuerzan UTF-8; usa Windows Terminal si persiste. |

Licencia de los datos: CC BY-SA 3.0 (DBpedia). Los datos no se redistribuyen en este repositorio.
