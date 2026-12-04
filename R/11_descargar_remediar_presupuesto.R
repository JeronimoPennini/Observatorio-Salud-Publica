# Descarga las fuentes originales del ejemplo presupuestario y del deflactor.
# El presupuesto es el PDF oficial ONP 2019; sus dos filas relevantes se
# transcriben de la tabla de la página impresa 110 y se validan en el paso 12.
dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)

descargar_validado <- function(url, destino, validador) {
  temporal <- tempfile(tmpdir = dirname(destino), fileext = ".download")
  on.exit(unlink(temporal), add = TRUE)
  utils::download.file(url, temporal, mode = "wb", quiet = TRUE)
  if (!file.exists(temporal) || file.info(temporal)$size < 1000) {
    stop("La descarga quedó vacía o incompleta: ", url)
  }
  validador(temporal)
  if (!file.copy(temporal, destino, overwrite = TRUE)) {
    stop("No se pudo guardar el archivo original en ", destino)
  }
  message("Descargado y validado: ", destino)
}

url_onp <- "https://www.mecon.gob.ar/onp/documentos/fisica_presupuesto/2019/4totrim19.pdf"
url_ipc <- "https://www.indec.gob.ar/ftp/cuadros/economia/serie_ipc_divisiones.csv"

descargar_validado(url_onp, "data/raw/onp_ejecucion_4totrim_2019.pdf", function(path) {
  con <- file(path, "rb"); on.exit(close(con))
  firma <- rawToChar(readBin(con, "raw", n = 5L))
  if (!identical(firma, "%PDF-")) stop("El recurso ONP no parece ser un PDF.")
})

descargar_validado(url_ipc, "data/raw/indec_serie_ipc_divisiones.csv", function(path) {
  ipc <- data.table::fread(path, sep = ";", encoding = "Latin-1", dec = ",", nrows = 0)
  requeridas <- c("Codigo", "Descripcion", "Clasificador", "Periodo", "Indice_IPC", "Region")
  if (!identical(names(ipc), c("Codigo", "Descripcion", "Clasificador", "Periodo",
                               "Indice_IPC", "v_m_IPC", "v_i_a_IPC", "Region"))) {
    stop("Cambió el esquema del CSV IPC de INDEC: revisar encabezados antes de procesar.")
  }
})

metadata_path <- "metadata/indicadores.yml"
metadata_lines <- readLines(metadata_path, warn = FALSE, encoding = "UTF-8")
fecha <- format(Sys.Date(), "%Y-%m-%d")
for (id in c("remediar_presupuesto", "ipc_indec")) {
  inicio <- which(metadata_lines == paste0("  - id: ", id))
  if (length(inicio) != 1L) stop("No se encontró un registro único en metadata para ", id)
  siguientes <- which(seq_along(metadata_lines) > inicio & grepl("^  - id:", metadata_lines))
  fin <- if (length(siguientes)) min(siguientes) - 1L else length(metadata_lines)
  fecha_linea <- which(seq_along(metadata_lines) >= inicio & seq_along(metadata_lines) <= fin &
                         grepl("^    fecha_descarga:", metadata_lines))
  if (length(fecha_linea) != 1L) stop("El registro de metadata debe tener una fecha_descarga para ", id)
  metadata_lines[fecha_linea] <- paste0("    fecha_descarga: \"", fecha, "\"")
}
writeLines(metadata_lines, metadata_path, useBytes = TRUE)
message("Fechas de descarga actualizadas en ", metadata_path)
