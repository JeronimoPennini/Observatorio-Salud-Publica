# Descarga atómica: instala la nueva copia solo después de una transferencia válida.
descargar_si_falta <- function(url, destino, descripcion) {
  forzar <- tolower(Sys.getenv("ACTUALIZAR_FORZAR_DESCARGA", "false")) %in% c("true", "1", "yes")
  if (!forzar && file.exists(destino) && file.info(destino)$size > 0) {
    message("Ya existe: ", destino, " (", descripcion, ")")
    return(invisible(destino))
  }
  message("Descargando ", descripcion, " -> ", destino)
  temporal <- tempfile(pattern = paste0(".", basename(destino), ".tmp-"), tmpdir = dirname(destino))
  on.exit(unlink(temporal), add = TRUE)
  timeout_prev <- getOption("timeout")
  on.exit(options(timeout = timeout_prev), add = TRUE)
  options(timeout = max(300L, suppressWarnings(as.integer(timeout_prev))))
  ok <- tryCatch({
    estado <- suppressWarnings(utils::download.file(url, destfile = temporal, mode = "wb", quiet = FALSE))
    identical(as.integer(estado), 0L) && file.exists(temporal) && file.info(temporal)$size > 0
  }, error = function(e) {
    warning("download.file falló para ", url, ": ", e$message, " — intentando con curl.")
    FALSE
  })
  if (!ok) {
    unlink(temporal)
    curl <- Sys.which(if (.Platform$OS.type == "windows") "curl.exe" else "curl")
    if (!nzchar(curl)) stop("No se encontró curl para descargar: ", url)
    status <- system2(curl, args = c("-fSL", "--connect-timeout", "20", "--max-time", "300",
                                    "--retry", "3", "--retry-delay", "5",
                                    "-o", shQuote(temporal), shQuote(url)))
    if (status != 0 || !file.exists(temporal) || file.info(temporal)$size == 0) {
      stop("No se pudo descargar; se conserva la copia anterior si existía: ", destino)
    }
  }

  respaldo <- NULL
  if (file.exists(destino)) {
    respaldo <- tempfile(pattern = paste0(".", basename(destino), ".bak-"), tmpdir = dirname(destino))
    if (!file.rename(destino, respaldo)) stop("No se pudo resguardar el archivo anterior: ", destino)
  }
  reemplazado <- file.rename(temporal, destino)
  if (!reemplazado) {
    if (!is.null(respaldo)) file.rename(respaldo, destino)
    stop("No se pudo instalar la descarga nueva; se restauró la copia anterior: ", destino)
  }
  if (!is.null(respaldo)) unlink(respaldo)
  invisible(destino)
}
