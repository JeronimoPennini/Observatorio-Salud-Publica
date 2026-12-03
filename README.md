# Observatorio de Salud Pública – Argentina

Sitio web estático y flujo de análisis reproducible en **R + Quarto** sobre la **mortalidad por provincia en la República Argentina (2010–2024)** y la exposición potencial a cambios en el acceso a **medicamentos esenciales (programa Remediar)**.

## Captura del sitio

![Mapa provincial interactivo del Observatorio de Salud Pública – Argentina](assets/captura_sitio.png)

## Qué incluye actualmente

- **Carga de Enfermedad (`carga-enfermedad.qmd`):** mapa de rectángulos de DALYs nacionales de la OMS y comparador de mortalidad por tipo de cáncer entre jurisdicciones.

- **Portada (`index.qmd`):** tarjetas de indicadores clave del último año disponible (`2024`), tendencia nacional 2010–2024, módulos del Observatorio y tabla estática con resumen de causas CIE-10.
- **Mapa provincial (`mortalidad/mapa.qmd`):** mapa coroplético `leaflet` de las 24 jurisdicciones con selectores de grupo de causas CIE-10, sexo y año (`2010–2024`), leyenda dinámica e intervalos de confianza del 95% (Gamma, Fay & Feuer, 1997).
- **Tendencias (`mortalidad/tendencias.qmd`):** series temporales interactivas `plotly` comparando las 24 jurisdicciones frente al **Total País**, con aislamiento desde la leyenda y señalización del empalme de bases censales `2010–2021` / `2022–2024`.
- **Tablas y descarga (`mortalidad/tablas.qmd`):** tabla `reactable` + `crosstalk` con las `11.250` combinaciones año × jurisdicción × sexo × causa, filtros combinables, búsqueda global y descarga CSV.
- **Metodología y validación (`mortalidad/metodologia.qmd`):** definición exhaustiva de causas CIE-10, estandarización directa OMS 2000–2025 (Ahmad et al., 2001) en 5 tramos etarios, empalme censal Censo 2010/2022, registro anual de exclusiones y validación nacional contra la serie histórica DEIS (`diferencia = 0` entre 2005 y 2024).
- **Monitor Remediar (`remediar/`):** comparación de listados 2021/2026, exposición provincial, serie nacional de tratamientos 2022–2025, reducción provincial 2024–2025 y línea de base jurisdiccional 2022 con tasas según población sin obra social/prepaga.
- **Acerca del Observatorio (`acerca.qmd`):** propósito, alcance, autoría, enlaces personales y cómo citar el proyecto.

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
```

El CSV de DALYs se puede regenerar con `python R/06_daly_oms.py <directorio>` usando Python con `openpyxl`. El directorio debe contener los ocho archivos XLSX de DALYs por país, edad y sexo de [Global Health Estimates 2023 de la OMS](https://www.who.int/data/gho/data/themes/mortality-and-global-health-estimates/global-health-estimates-leading-causes-of-dalys), guardados como `AAAA.xlsx`. El sitio renderiza con el subconjunto argentino versionado.

## Publicación automática

El workflow [`.github/workflows/publish.yml`](.github/workflows/publish.yml) restaura el entorno `renv`, renderiza el sitio con Quarto y publica el contenido de `_site/` en GitHub Pages automáticamente en cada `push` a `main`. La fuente de publicación del repositorio es **GitHub Actions**.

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
│   ├── utils.R                 # Catálogos, pesos OMS 2000–2025 y funciones estadísticas
│   ├── 06_remediar_eph_ic.R     # Bootstrap aproximado de IC EPH para dos semestres
│   └── site_helpers.R          # Helpers de formato y notas de fuente para Quarto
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
