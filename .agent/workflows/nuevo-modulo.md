# Flujo para incorporar un módulo

1. **Descargar:** verificar la página de la fuente, URL directa, condiciones de uso, fecha de edición y formato. Crear un script reproducible en `R/` que descargue primero a un archivo temporal y solo reemplace el archivo crudo validado en `data/raw/`.
2. **Limpiar:** inspeccionar nombres, tipos, categorías, geografía, período y faltantes reales; documentar las decisiones y guardar datos procesados en `data/processed/`.
3. **Calcular:** usar funciones compartidas existentes cuando corresponda. Agregar controles de totales, dominios y comparabilidad; no completar faltantes con valores supuestos.
4. **Graficar:** crear una página `.qmd` con visualizaciones y tablas descargables cuando sean útiles; indicar fuente, edición y fecha de actualización.
5. **Actualizar `metadata/indicadores.yml`:** agregar o actualizar fuente, enlace, licencia, fecha de descarga, última edición y periodicidad. No declarar licencias no verificadas.
6. **Agregar a `_quarto.yml`:** incluir la nueva página en la navegación y en los patrones de render apropiados.
7. **Renderizar:** ejecutar `quarto render` desde la raíz. Corregir los errores antes de avanzar a otra etapa.
8. **Registrar pendientes:** si la fuente no está disponible, cambió de formato o no puede validarse, mostrar el estado en la página y documentarlo en `docs/pendientes.md`.
