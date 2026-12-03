# Funciones auxiliares para las páginas Quarto del Observatorio de Salud Pública

#' Carga la tabla procesada de tasas de mortalidad con ordenamiento consistente
#'
#' @param ruta Ruta relativa al archivo RDS (resuelve raíz del proyecto automáticamente).
#' @return data.table con tasas de mortalidad 2010-2024.
cargar_tasas_mortalidad <- function(ruta = "data/processed/mortalidad_tasas.rds") {
  ruta_final <- if (file.exists(ruta)) ruta else file.path("..", ruta)
  dt <- data.table::as.data.table(readRDS(ruta_final))
  data.table::setorder(dt, anio, cod_prov, sexo, orden)
  dt
}

#' Resuelve ruta de un archivo del proyecto tanto desde la raíz como desde subcarpetas
#'
#' @param ruta Ruta relativa desde la raíz del repositorio.
#' @return Ruta existente en disco.
ruta_proyecto <- function(ruta) {
  if (file.exists(ruta)) return(ruta)
  alt <- file.path("..", ruta)
  if (file.exists(alt)) return(alt)
  stop("No se encontró el archivo: ", ruta)
}

#' Formatea enteros con separador de miles argentino (punto)
fmt_entero <- function(x) {
  formatC(round(x), format = "f", digits = 0, big.mark = ".", decimal.mark = ",")
}

#' Formatea números decimales con coma decimal y punto de miles
fmt_num <- function(x, decimales = 2) {
  formatC(x, format = "f", digits = decimales, big.mark = ".", decimal.mark = ",")
}

#' Genera bloque HTML estandarizado de fuente y fecha al pie de gráficos, mapas y tablas
#'
#' @param texto_fuente Descripción de las fuentes utilizadas.
#' @param ruta_datos Ruta al archivo procesado para extraer fecha de actualización.
#' @return Objeto htmltools::div con la clase `obs-source-note`.
nota_fuente <- function(
  texto_fuente = "DEIS (Ministerio de Salud de la Nación, defunciones 2010–2024) e INDEC (proyecciones base Censo 2010 para 2010–2021 y base Censo 2022 para 2022–2024). Estandarización directa OMS 2000–2025.",
  ruta_datos = "data/processed/mortalidad_tasas.rds"
) {
  ruta_real <- ruta_proyecto(ruta_datos)
  fecha_datos <- format(as.Date(file.info(ruta_real)$mtime), "%d/%m/%Y")
  fecha_render <- format(Sys.Date(), "%d/%m/%Y")
  paste0(
    '<div class="obs-source-note"><strong>Fuente: </strong>',
    htmltools::htmlEscape(texto_fuente),
    ' <span>Actualización de base procesada: ', fecha_datos,
    ' · Renderizado: ', fecha_render, '.</span></div>'
  )
}
