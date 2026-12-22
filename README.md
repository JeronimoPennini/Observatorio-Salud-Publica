# Observatorio de Salud Pública – Argentina

Sitio web estático y flujo de análisis reproducible en **R + Quarto** sobre la **mortalidad por provincia en la República Argentina (2010–2024)** y la exposición potencial a cambios en el acceso a **medicamentos esenciales (programa Remediar)**.

## Captura del sitio

![Mapa provincial interactivo del Observatorio de Salud Pública – Argentina](assets/captura_sitio.png)

## Qué incluye el Observatorio (8 dimensiones)

- **Inicio (`index.qmd`):** síntesis ejecutiva del estado sanitario argentino, indicadores clave, desigualdades territoriales, novedades de fuentes y acceso visual a todos los módulos.
- **Estadísticas vitales y demografía (`estadisticas-vitales/index.qmd`, `mortalidad/*.qmd`, `materno-infantil/*.qmd`):** mapa provincial `leaflet`, tendencias históricas `plotly` (2010–2024), subgrupos CIE-10, causas externas, calidad de registro, tablas `reactable` descargables y estructura etaria poblacional.
- **Epidemiología y situación sanitaria (`epidemiologia/index.qmd`, `epidemiologia/boletines.qmd`, `daly.qmd`, `cancer.qmd`, `vigilancia/*.qmd`):** sistema automatizado sin IA para Boletines Epidemiológicos Nacionales (BEN), carga de enfermedad OMS (DALYs), mortalidad e incidencia estimada de cáncer, perfil provincial ENFR 2018 y eventos notificables.
- **Sistema de salud y servicios sanitarios (`sistema-salud/index.qmd`, `sistema-salud/cobertura.qmd`, `servicios-determinantes/*.qmd`):** segmentación de cobertura sanitaria según Censo 2022 y EPH (31 aglomerados), establecimientos/recursos humanos (REFES/REFEPS) y egresos hospitalarios.
- **Medicamentos y tecnologías sanitarias (`medicamentos/index.qmd`, `medicamentos/ets.qmd`, `remediar/*.qmd`):** monitor del Programa Remediar (2021 vs 2026), población expuesta, distribución territorial, presupuesto ONP y repositorio oficial completo de Evaluaciones de Tecnologías Sanitarias de **CONETEC** (`R/13_remediar_ets_conetec.R`).
- **Determinantes sociales y ambientales (`determinantes/index.qmd`, `servicios-determinantes/determinantes.qmd`):** serie semestral INDEC EPH 2016–2026 de vivienda, hacinamiento, agua de red, cloacas, gas, cercanía a basurales, zonas inundables y clima educativo (`R/14_determinantes_eph.R`).
- **Biblioteca de evidencia (`biblioteca/index.qmd`):** catálogo transversal de documentos oficiales, normativa, evaluaciones CONETEC, boletines BEN y referencias científicas (`data/manual/biblioteca_evidencia.csv`).
- **Fuentes y metodología (`metodologia/index.qmd`, `mortalidad/metodologia.qmd`, `fuentes.qmd`, `docs/pendientes.qmd`, `docs/arquitectura_ben.md`):** numeradores, denominadores, fórmulas, estándares OMS, validaciones, brechas documentadas y documentación completa del sistema BEN.

Las limitaciones y fuentes por validar están detalladas en [`docs/pendientes.md`](docs/pendientes.md). Las páginas señalan cuándo una fuente fue localizada, pero sus datos no están descargados y verificados.

El seguimiento mensual de Remediar queda pendiente de una fuente con envíos de botiquines y tratamientos por mes y jurisdicción, fechas de corte y cobertura comparable antes y después del cambio normativo.

## Fuentes oficiales y fecha de descarga

Los archivos procesados en `data/processed/` fueron generados a partir de fuentes públicas descargadas el **02/12/2026** mediante `R/01_descarga.R`:

| Fuente | Recurso | Período / Alcance | Fecha de descarga |
| :--- | :--- | :--- | :--- |
| **DEIS – Ministerio de Salud** | [Defunciones ocurridas y registradas (datos.salud.gob.ar)](https://datos.salud.gob.ar/dataset/27c588e8-43d0-411a-a40c-7ecc563c2c9f) | 2005–2022, 2023 y 2024 | 02/12/2026 |
| **DEIS – Ministerio de Salud** | [Serie histórica de defunciones por jurisdicción](https://datos.salud.gob.ar/dataset/76ce7d19-921d-4d17-bb20-73c1fe55f07e) | 1914–2024 (validación nacional) | 02/12/2026 |
| **INDEC** | [Proyecciones provinciales base Censo 2010 (`c2_proyecciones_prov_2010_2040.xls`)](https://www.indec.gob.ar/ftp/cuadros/poblacion/c2_proyecciones_prov_2010_2040.xls) | 2010–2021 | 02/12/2026 |
| **INDEC** | [Proyecciones provinciales base Censo 2022 (`proyecciones_jurisdicciones_2022_2040_base.csv` y `c1`)](https://www.indec.gob.ar/ftp/cuadros/poblacion/proyecciones_jurisdicciones_2022_2040_base.csv) | 2022–2024 | 02/12/2026 |
| **geoAr / Política Argentina** | [Polígonos provinciales simplificados (`provincias_simplified.geojson`)](https://raw.githubusercontent.com/politicaargentina/data_warehouse/master/geoAr/data/provincias_simplified.geojson) | 24 jurisdicciones | 02/12/2026 |

## Reproducibilidad local

### Requisitos
- **R** (`>= 4.6.1`, versión fijada en `renv.lock`)
- **Quarto CLI** (`>= 1.9.38`)

### Pasos para renderizar el sitio localmente

1. Clonar el repositorio y abrir la raíz del proyecto:
   ```bash
   git clone https://github.com/JeronimoPennini/Observatorio-Salud-Publica.git
   cd Observatorio-Salud-Publica
   ```
2. Restaurar las dependencias exactas de R con `renv`:
   ```r
   Rscript -e "renv::restore()"
   ```
3. Renderizar el sitio estático completo (utiliza los archivos livianos ya validados en `data/processed/`):
   ```bash
   quarto render
   ```
   El resultado queda generado en `_site/index.html`.

### Opcional: regenerar datos desde fuentes crudas

Los archivos crudos (`data/raw/`) no se versionan en Git por su tamaño. Para volver a descargarlos y recalcular las tablas procesadas:

```bash
Rscript R/01_descarga.R
Rscript R/02_limpieza.R
Rscript R/03_tasas.R
Rscript R/07_mortalidad_subgrupos.R
Rscript R/08_calidad_mortalidad.R
Rscript R/11_descargar_remediar_presupuesto.R
Rscript R/12_procesar_remediar_presupuesto.R
```

Los listados de Remediar se generan con `R/04_remediar_listados.R` y los intervalos de EPH con `R/06_remediar_eph_ic.R` (los microdatos ZIP se descargan si faltan). En cambio, `R/05_remediar_exposicion.R` requiere los 24 cuadros provinciales `c2022_*_salud_c2_*.xlsx`, el total nacional `c2022_tp_salud_c2.xlsx` y el archivo de indicadores `eph_indicadores_hogares_1_sem_2026.xls`, que no están en `data/raw/remediar/` ni se descargan con un script; ver [`docs/pendientes.md`](docs/pendientes.md).

El CSV de DALYs se puede regenerar con `python R/06_daly_oms.py <directorio>` usando Python con `openpyxl`. El directorio debe contener los ocho archivos XLSX de DALYs por país, edad y sexo de [Global Health Estimates 2023 de la OMS](https://www.who.int/data/gho/data/themes/mortality-and-global-health-estimates/global-health-estimates-leading-causes-of-dalys), guardados como `AAAA.xlsx`. El sitio renderiza con el subconjunto argentino versionado.

## Publicación automática

El workflow [`.github/workflows/publish.yml`](.github/workflows/publish.yml) restaura el entorno `renv`, renderiza el sitio con Quarto y publica el contenido de `_site/` en GitHub Pages automáticamente en cada `push` a `main`. La fuente de publicación del repositorio es **GitHub Actions**.

### Actualización programada

El workflow [`.github/workflows/actualizar.yml`](.github/workflows/actualizar.yml) se ejecuta semanalmente y también se puede iniciar a mano desde **Actions → Actualizar datos del Observatorio → Run workflow**. Ejecuta `R/10_actualizar.R`, que descarga las fuentes DEIS/INDEC configuradas en `R/01_descarga.R`, vuelve a procesar mortalidad y actualiza las fechas de descarga correspondientes en `metadata/indicadores.yml`.

Para actualizar localmente:

```bash
Rscript R/10_actualizar.R
quarto render
```

### Sistema determinístico de Boletines Epidemiológicos Nacionales (Python sin IA)

El workflow diario [`.github/workflows/update_ben.yml`](.github/workflows/update_ben.yml) ejecuta `python -m python.run_ben_pipeline` utilizando exclusivamente `PyMuPDF`, `pdfplumber`, `Tesseract OCR`, expresiones regulares, diccionarios epidemiológicos controlados y reglas determinísticas (sin modelos de IA ni APIs de LLM). Los PDFs archivados y las bases JSON normalizadas (`index.json`, `events.json`, `indicators.json`, `extracted/`) se versionan en `data/boletines/` y se integran en `epidemiologia/boletines.qmd`.

Para ejecutar manualmente el procesamiento y sus pruebas unitarias:

```bash
python -m pip install -r requirements.txt
python -m python.run_ben_pipeline --years 2026 --max-per-year 5
pytest -v
```

Ver el detalle completo del esquema JSON, reglas de calidad y limitaciones en [`docs/arquitectura_ben.md`](docs/arquitectura_ben.md).

Si una descarga falla, los archivos crudos se descargan primero a temporales; el archivo anterior se conserva hasta completar la descarga. El flujo no procesa ni publica datos nuevos si falla una descarga o una validación. Renderiza el sitio con las tablas procesadas anteriores, publica un aviso con la fecha de la última actualización exitosa y termina la ejecución de Actions con error.

El workflow requiere permisos de GitHub Actions para **leer/escribir contenido** (`contents: write`), **publicar GitHub Pages** (`pages: write`) y solicitar el token de despliegue (`id-token: write`). La opción de publicación de Pages del repositorio debe estar configurada en **GitHub Actions**. Los datos crudos permanecen fuera de Git; solo se guardan los procesados, el inventario y el estado de actualización.

Para comprobar localmente la ruta de fallo sin descargar fuentes oficiales, en PowerShell se puede ejecutar:

```powershell
$env:ACTUALIZAR_SIMULAR_FALLA = "true"
Rscript R/10_actualizar.R
Remove-Item Env:ACTUALIZAR_SIMULAR_FALLA
```

La simulación intenta una descarga a una dirección local no disponible en un archivo temporal con contenido centinela. Comprueba que ese archivo previo quede intacto, registra el aviso y devuelve error sin modificar las tablas procesadas.

## Estructura del repositorio

```text
├── _quarto.yml                 # Configuración global del sitio Quarto
├── styles.css                  # Estilos compatibles con modo claro y oscuro
├── index.qmd                   # Portada, indicadores y tendencia nacional
├── acerca.qmd                  # Propósito, autoría, contacto y citación
├── mortalidad/
│   ├── mapa.qmd                # Mapa coroplético provincial (leaflet)
│   ├── tendencias.qmd          # Series temporales 2010–2024 (plotly)
│   ├── tablas.qmd              # Tabla interactiva y descarga CSV (reactable)
│   └── metodologia.qmd         # Metodología CIE-10, OMS, IC Gamma y auditoría
├── remediar/
│   ├── index.qmd               # Resumen del monitor de medicamentos esenciales
│   ├── listado.qmd              # Comparación de los listados 2021 y 2026
│   ├── exposicion.qmd           # Cobertura, EPH, ENFR y cruce con botiquines
│   ├── analisis.qmd             # Análisis epidemiológico del cambio de Remediar
│   └── distribucion.qmd         # Línea de base jurisdiccional de botiquines 2022
├── R/
│   ├── 01_descarga.R           # Descarga reproducible de DEIS, INDEC y geoAr
│   ├── 02_limpieza.R           # Armonización, exclusiones y validación nacional
│   ├── 03_tasas.R              # Cálculo de tasas brutas, ajustadas e IC 95%
│   ├── 04_remediar_listados.R  # Listados de medicamentos 2021 y 2026
│   ├── 05_remediar_exposicion.R # Cobertura censal, ENFR y EPH de Remediar
│   ├── 06_daly_oms.py          # Procesa las hojas XLSX de DALYs de la OMS
│   ├── 06_remediar_eph_ic.R    # Bootstrap aproximado de IC EPH para dos semestres
│   ├── 07_mortalidad_subgrupos.R # Tasas de subgrupos de causas seleccionados
│   ├── 08_calidad_mortalidad.R # Indicadores de calidad y causas mal definidas
│   ├── 10_actualizar.R         # Actualización programada y estado de la descarga
│   ├── 11_descargar_remediar_presupuesto.R # Descarga de fuentes ONP e IPC a data/raw
│   ├── 12_procesar_remediar_presupuesto.R  # Valida extracto ONP y procesa IPC a data/processed
│   ├── download_helpers.R      # Descarga atómica con respaldo del archivo anterior
│   ├── site_helpers.R          # Helpers de formato y notas de fuente para Quarto
│   └── utils.R                 # Catálogos, pesos OMS 2000–2025 y funciones estadísticas
├── data/
│   └── processed/              # Tablas procesadas, geometrías y auditorías CSV/RDS
├── assets/
│   └── captura_sitio.png       # Captura del sitio renderizado
├── renv.lock                   # Lockfile de dependencias R
├── .github/workflows/publish.yml
├── LICENSE
└── README.md
```

## Licencia

Este proyecto adopta una licencia dual detallada en [`LICENSE`](LICENSE):
- **Código fuente y scripts:** Licencia **MIT**.
- **Productos analíticos, tablas procesadas y visualizaciones:** Licencia **Creative Commons Atribución 4.0 Internacional (CC BY 4.0)**.

## Cómo citar

> Pennini, J. (2026). *Observatorio de Salud Pública – Argentina: Mortalidad por provincia (2010–2024) y acceso a medicamentos esenciales*. Repositorio GitHub: https://github.com/JeronimoPennini/Observatorio-Salud-Publica (Fuentes primarias: DEIS – Ministerio de Salud de la Nación e INDEC).
