# Reglas del proyecto

- Respetar la estructura, el estilo visual y la navegación existentes; no romper enlaces actuales.
- Reutilizar las funciones existentes de tasas ajustadas e intervalos de confianza en `R/utils.R`; no reescribirlas.
- Descargar fuentes mediante scripts reproducibles en `R/` y guardar archivos originales en `data/raw/`. Guardar los procesados en `data/processed/` como RDS o Parquet.
- Registrar cada indicador en `metadata/indicadores.yml` con `id`, `nombre`, `modulo`, `fuente`, `url`, `licencia`, `fecha_descarga`, `ultima_edicion` y `periodicidad`.
- No inventar datos, cifras, códigos ni estructura de columnas. Verificar URL y esquema de cada fuente antes de usarla. Si falta o cambió una fuente, mostrar un aviso en el módulo y documentar el problema en `docs/pendientes.md`.
- Cada página Quarto debe renderizar sin errores y toda página nueva debe estar incluida en `_quarto.yml`.
- Escribir en español rioplatense y evitar afirmaciones causales sin respaldo. En análisis ecológicos, advertir sobre la falacia ecológica. Para eventos poco frecuentes, advertir sobre inestabilidad y evaluar agregación temporal o intervalos exactos.
- Las páginas nuevas deben indicar fuente, edición/año y fecha de actualización, y documentar el método en su página de metodología correspondiente.
