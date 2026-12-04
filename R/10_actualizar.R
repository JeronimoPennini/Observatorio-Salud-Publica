# Actualización transaccional del conjunto vigente de mortalidad.
# Si una descarga o validación falla, registra el estado y termina con error;
# el workflow renderiza los datos procesados anteriores con un aviso visible.

dir.create("metadata", recursive = TRUE, showWarnings = FALSE)
estado_path <- "metadata/estado_actualizacion.yml"
estado_anterior <- if (file.exists(estado_path)) yaml::read_yaml(estado_path) else list()
fecha_previa <- estado_anterior$ultima_actualizacion_exitosa
if (is.null(fecha_previa)) {
  meta_previa <- yaml::read_yaml("metadata/indicadores.yml")$indicadores
  fechas <- vapply(meta_previa, function(x) {
    if (is.null(x$fecha_descarga)) NA_character_ else as.character(x$fecha_descarga)
  }, character(1))
  fecha_previa <- if (all(is.na(fechas))) NA_character_ else max(fechas, na.rm = TRUE)
}

actualizar_metadata <- function() {
  archivo <- "metadata/indicadores.yml"
  meta <- yaml::read_yaml(archivo)
  hoy <- format(Sys.Date(), "%Y-%m-%d")
  for (i in seq_along(meta$indicadores)) {
    if (meta$indicadores[[i]]$id %in% c("mortalidad_deis", "poblacion_indec")) {
      meta$indicadores[[i]]$fecha_descarga <- hoy
    }
  }
  yaml::write_yaml(meta, archivo)
}

simular <- tolower(Sys.getenv("ACTUALIZAR_SIMULAR_FALLA", "false")) %in% c("true", "1", "yes")
error <- tryCatch({
  if (simular) {
    source("R/download_helpers.R")
    Sys.setenv(ACTUALIZAR_FORZAR_DESCARGA = "true")
    carpeta_prueba <- tempfile("prueba-descarga-")
    dir.create(carpeta_prueba)
    archivo_prueba <- file.path(carpeta_prueba, "copia.csv")
    writeLines("copia-anterior-valida", archivo_prueba, useBytes = TRUE)
    fallo_prueba <- try(descargar_si_falta("http://127.0.0.1:1/no-disponible", archivo_prueba,
                                           "prueba de fallo"), silent = TRUE)
    copia_conservada <- file.exists(archivo_prueba) &&
      identical(readLines(archivo_prueba, warn = FALSE), "copia-anterior-valida")
    unlink(archivo_prueba)
    unlink(carpeta_prueba)
    if (!inherits(fallo_prueba, "try-error") || !copia_conservada) {
      stop("La prueba de descarga fallida no conservó la copia anterior.")
    }
    message("Falla simulada: la descarga temporal falló y se conservó la copia anterior.")
    stop("Falla de descarga simulada para comprobar la conservación de datos.")
  }
  Sys.setenv(ACTUALIZAR_FORZAR_DESCARGA = "true")
  for (archivo in c("R/01_descarga.R", "R/02_limpieza.R", "R/03_tasas.R", "R/07_mortalidad_subgrupos.R")) {
    message("Ejecutando ", archivo)
    sys.source(archivo, envir = .GlobalEnv)
  }
  actualizar_metadata()
  NULL
}, error = function(e) e)

if (is.null(error)) {
  yaml::write_yaml(list(
    estado = "actualizado",
    ultima_actualizacion_exitosa = format(Sys.Date(), "%Y-%m-%d"),
    ultimo_intento = format(Sys.time(), "%Y-%m-%d %H:%M:%S", tz = "UTC", usetz = TRUE),
    motivo = NULL
  ), estado_path)
  message("Actualización, procesamiento y validaciones completados.")
} else {
  yaml::write_yaml(list(
    estado = "fallo",
    ultima_actualizacion_exitosa = fecha_previa,
    ultimo_intento = format(Sys.time(), "%Y-%m-%d %H:%M:%S", tz = "UTC", usetz = TRUE),
    motivo = "Falló una descarga o una validación; se conservan las tablas procesadas anteriores."
  ), estado_path)
  stop(conditionMessage(error), call. = FALSE)
}
