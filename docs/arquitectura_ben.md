# Documentación técnica del Observatorio y sistema determinístico BEN

## 1. Nueva arquitectura temática del Observatorio

El sitio Quarto (`_quarto.yml`) organiza todos los análisis existentes y las incorporaciones nuevas en ocho dimensiones:

1. **Inicio (`index.qmd`):** síntesis ejecutiva del estado sanitario argentino, indicadores clave, brechas territoriales, estado de actualización de fuentes y acceso visual a las 7 dimensiones.
2. **Estadísticas vitales y demografía (`estadisticas-vitales/index.qmd`):** integra mortalidad general y por causas CIE-10 (`mortalidad/*.qmd`), calidad de registro, AVPP/evitable y materno-infantil (`materno-infantil/natalidad.qmd`, `materno-infantil/mortalidad-infantil.qmd`), más estructura etaria poblacional (`2010` vs `2024`).
3. **Epidemiología y situación sanitaria (`epidemiologia/index.qmd`, `epidemiologia/boletines.qmd`):** reúne el sistema automatizado de Boletines Epidemiológicos Nacionales (BEN), carga de enfermedad OMS (`daly.qmd`), mortalidad e incidencia estimada de cáncer (`cancer.qmd`, `carga-enfermedad/incidencia-cancer.qmd`), perfil provincial ENFR 2018, eventos notificables (`vigilancia/*`) y vacunación.
4. **Sistema de salud y servicios sanitarios (`sistema-salud/index.qmd`, `sistema-salud/cobertura.qmd`):** presenta cobertura sanitaria provincial (Censo 2022) y urbana (EPH 2016–2026), y enlaza `servicios-determinantes/recursos.qmd` y `servicios-determinantes/egresos.qmd`.
5. **Medicamentos y tecnologías sanitarias (`medicamentos/index.qmd`, `medicamentos/ets.qmd`):** agrupa el monitor completo del Programa Remediar (`remediar/*.qmd`) junto al repositorio oficial de Evaluaciones de Tecnologías Sanitarias de CONETEC (`R/13_remediar_ets_conetec.R` → `data/manual/ets_argentina.csv`).
6. **Determinantes sociales y ambientales (`determinantes/index.qmd`):** incorpora la serie oficial semestral EPH (31 aglomerados, `2016–2026`) procesada por `R/14_determinantes_eph.R` y enlaza desigualdades censales provinciales (`servicios-determinantes/determinantes.qmd`).
7. **Biblioteca de evidencia (`biblioteca/index.qmd`):** catálogo transversal filtrable (`data/manual/biblioteca_evidencia.csv` + informes CONETEC + ediciones BEN).
8. **Fuentes y metodología (`metodologia/index.qmd`, `mortalidad/metodologia.qmd`, `fuentes.qmd`, `docs/pendientes.qmd`):** numeradores, denominadores, fórmulas, estándares OMS, empalmes censales, control de calidad y brechas documentadas.

### Reorganización, conservación y retiro

- **Conservadas sin romper enlaces:** todas las rutas existentes (`mortalidad/*.qmd`, `remediar/*.qmd`, `daly.qmd`, `cancer.qmd`, `vigilancia/*.qmd`, `materno-infantil/*.qmd`, `servicios-determinantes/*.qmd`, `carga-enfermedad/incidencia-cancer.qmd`, `fuentes.qmd`, `acerca.qmd`).
- **Reubicadas en navegación:** los accesos de menú antes distribuidos en 8 pestañas ad hoc pasaron a la jerarquía de 8 dimensiones temáticas.
- **Mantenidas como páginas-puente:** `carga-enfermedad.qmd` y `remediar/entregas-vs-presupuesto.qmd` permanecen renderizadas y accesibles para evitar enlaces rotos desde marcadores o referencias externas.

---

## 2. Sistema automatizado de Boletines Epidemiológicos Nacionales (BEN) — 100 % sin IA

Todo el procesamiento de los boletines semanales de la Dirección de Epidemiología (MSAL) opera de manera **reproducible y determinística**, sin modelos de lenguaje ni APIs de inteligencia artificial.

### Scripts Python (`python/`)

- `python/ben_common.py`: normalización de URLs de `argentina.gob.ar` (incluido el patrón CMS `blank:#/sites/default/files/...`), cálculo de SHA-256, IDs canónicos (`BEN-NNN-SEXX-YYYY`) y escritura atómica JSON.
- `python/ben_dictionaries.py`: catálogos cerrados de jurisdicciones (24 provincias + Total País, evitando colisiones CABA vs Provincia de Buenos Aires), diccionario controlado de enfermedades/eventos y parser numérico argentino (`parse_ar_number`) que distingue separadores de miles de decimales y marca ambigüedades para revisión manual.
- `python/ben_scraper.py`: consulta `https://www.argentina.gob.ar/salud/boletin-epidemiologico-nacional` y páginas anuales, descarga PDFs validando cabecera `%PDF`, detecta cambios de hash respecto del archivo guardado y conserva revisiones previas en `historico/` sin sobrescribirlas silenciosamente.
- `python/ben_extractor.py`: lectura determinística página por página con `PyMuPDF`, análisis de tabla estructurada ENO con `pdfplumber`, detección automática de PDFs escaneados (`<60` caracteres/página) con hook determinístico de OCR (`Tesseract`), mapeo de índice/secciones con clasificación geográfica (`Nacional / Jurisdiccional` vs `Regional / Internacional`) para evitar mezclar cifras de otros países, y reglas de extracción cuantitativa trazables.
- `python/ben_quality.py`: deduplicación por clave compuesta, validación de unidades/períodos y asignación estricta de `estado_validacion` (`extraido_automaticamente`, `requiere_revision_manual`, `revisado`, `validado`, `error_extraccion`). Nunca marca automáticamente datos como `validado`.
- `python/run_ben_pipeline.py`: orquestador idempotente CLI que genera la base estructurada y registra corridas únicamente cuando detecta cambios reales.

### Esquema de datos JSON (`data/boletines/`)

- `data/boletines/raw/<anio>/<archivo>.pdf`: copia íntegra oficial del PDF original (y subcarpeta `historico/` ante reemplazos de hash).
- `data/boletines/extracted/<boletin_id>.json`: ficha completa por boletín (`meta`, `doc_info`, `secciones`, `eventos`, `indicadores`, `recomendaciones`, `control_calidad`).
- `data/boletines/index.json`: catálogo maestro indexado por `boletin_id`, año, semana, fecha de publicación, período de referencia, `sha256`, estado de validación, conteo de indicadores/revisiones y advertencias de calidad.
- `data/boletines/events.json`: eventos sanitarios y enfermedades identificadas por edición, páginas, secciones, jurisdicciones y mención textual de alerta/brote.
- `data/boletines/indicators.json`: base normalizada de indicadores cuantitativos con trazabilidad completa (`boletin_id`, `numero_ben`, `anio`, `semana_epidemiologica`, `evento_sanitario`, `enfermedad`, `jurisdiccion`, `indicador`, `valor`, `unidad`, `definicion_indicador`, `periodo_referencia`, `pagina_pdf`, `seccion_origen`, `texto_origen`, `url_documento`, `fecha_extraccion`, `metodo_extraccion`, `regla_extraccion`, `estado_validacion`).
- `data/boletines/processed/resumen_boletines.json`: vista resumida por edición consumida por Quarto.
- `data/boletines/runs.json`: registro histórico de ejecuciones en las que se produjeron novedades o cambios.

### Ejecución manual

```bash
python -m pip install -r requirements.txt
python -m python.run_ben_pipeline --years 2026 --max-per-year 5
pytest -v
```

Para reconstruir los JSON agregados sin volver a descargar desde internet:

```bash
python -m python.run_ben_pipeline --local-only
```

### Actualización automática (`.github/workflows/update_ben.yml`)

- **Frecuencia:** diaria a las `09:30 UTC` (`06:30 ART`) y ejecución manual (`workflow_dispatch`).
- **Pasos:** instala Python 3.12, `tesseract-ocr` + `tesseract-ocr-spa` y `requirements.txt`, ejecuta `python -m python.run_ben_pipeline`, corre `pytest -v` y verifica con `git diff --cached --quiet`.
- **Idempotencia:** si no existen boletines nuevos ni cambios de SHA-256 en el portal oficial, los JSON no modifican su contenido ni generan commits vacíos.

### Limitaciones documentadas de la extracción BEN

1. La estructura narrativa de los capítulos no es idéntica en todas las ediciones históricas, por lo que cifras en gráficos rasterizados o tablas sin bordes visibles no se infieren ni se completan sintéticamente.
2. Cuando un fragmento de texto menciona múltiples jurisdicciones, no nombra jurisdicción o presenta notación numérica potencialmente ambigua para conteos absolutos, el indicador se marca automáticamente como `requiere_revision_manual`.
3. En Windows local sin binario `tesseract` en `PATH`, los PDFs puramente escaneados quedan marcados como `requiere_revision_manual` y se procesan automáticamente con OCR cuando corren en Ubuntu (`update_ben.yml`).
4. Las cifras de Tabla ENO priorizados utilizan la ventana de corte declarada en cada edición (ej. `SE 1 a SE N-1` por retraso de notificación) y no deben graficarse como serie semanal homogénea entre distintos eventos sin verificar su definición.
