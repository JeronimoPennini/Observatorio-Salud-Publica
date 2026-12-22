# Procesamiento reproducible de indicadores de condiciones de vida y determinantes sociales
# Fuente: INDEC - Encuesta Permanente de Hogares (EPH), Total 31 aglomerados urbanos
# Archivo fuente: data/raw/remediar/eph_indicadores_hogares_1_sem_2026.xls

suppressPackageStartupMessages({
  library(data.table)
  library(readxl)
  library(stringr)
})

dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)

ruta_eph <- "data/raw/remediar/eph_indicadores_hogares_1_sem_2026.xls"
if (!file.exists(ruta_eph)) {
  stop("No se encontró el archivo EPH en ", ruta_eph)
}

extraer_hoja_eph <- function(ruta, hoja, universo) {
  raw <- suppressMessages(read_excel(ruta, sheet = hoja, col_names = FALSE))
  anios_row <- as.character(unlist(raw[3, ]))
  sem_row <- as.character(unlist(raw[4, ]))

  # Completar años hacia la derecha (celdas combinadas en Excel)
  anio_actual <- NA_character_
  for (j in 2:ncol(raw)) {
    val <- str_trim(anios_row[j])
    if (!is.na(val) && str_detect(val, "^20[12][0-9]$")) {
      anio_actual <- val
    }
    anios_row[j] <- anio_actual
  }

  col_meta <- data.table(
    col_idx = 2:ncol(raw),
    anio = as.integer(anios_row[2:ncol(raw)]),
    semestre_raw = str_trim(sem_row[2:ncol(raw)])
  )
  col_meta <- col_meta[!is.na(anio) & !is.na(semestre_raw)]
  col_meta[, semestre_num := fifelse(str_detect(semestre_raw, "^1"), 1L, 2L)]
  col_meta[, periodo := sprintf("%d (%d° sem.)", anio, semestre_num)]
  col_meta[, periodo_orden := anio + fifelse(semestre_num == 1L, 0.0, 0.5)]

  labels <- str_trim(as.character(raw[[1]]))

  seleccion <- list(
    list(row = 9,  dimension = "Vivienda",     indicador = "Calidad insuficiente de materiales de la vivienda", unidad = "%"),
    list(row = 16, dimension = "Hacinamiento", indicador = "Hogares/personas con hacinamiento crítico (>3 personas por cuarto)", unidad = "%"),
    list(row = 19, dimension = "Saneamiento",  indicador = "Saneamiento inadecuado", unidad = "%"),
    list(row = 22, dimension = "Saneamiento",  indicador = "Sin baño con descarga de agua", unidad = "%"),
    list(row = 28, dimension = "Agua",         indicador = "Disponibilidad de agua fuera de la vivienda", unidad = "%"),
    list(row = 33, dimension = "Agua",         indicador = "No accede a agua de red pública (agua corriente)", unidad = "%"),
    list(row = 36, dimension = "Cloacas",      indicador = "No accede a desagüe de inodoro a red pública (cloacas)", unidad = "%"),
    list(row = 39, dimension = "Servicios",    indicador = "No accede a gas de red", unidad = "%"),
    list(row = 41, dimension = "Servicios",    indicador = "No accede a algún servicio/red pública", unidad = "%"),
    list(row = 44, dimension = "Hábitat",      indicador = "Vivienda cercana a basurales (3 cuadras o menos)", unidad = "%"),
    list(row = 45, dimension = "Ambiente",     indicador = "Vivienda en zona inundable (últimos 12 meses)", unidad = "%")
  )

  if (hoja == "Serie Hogares") {
    seleccion <- c(seleccion, list(
      list(row = 55, dimension = "Cobertura sanitaria", indicador = "Todos los miembros cubiertos sólo por sistema público", unidad = "%"),
      list(row = 56, dimension = "Cobertura sanitaria", indicador = "Al menos un miembro cubierto sólo por sistema público", unidad = "%"),
      list(row = 60, dimension = "Educación",           indicador = "Clima educativo del hogar: Muy bajo", unidad = "%"),
      list(row = 61, dimension = "Educación",           indicador = "Clima educativo del hogar: Bajo", unidad = "%")
    ))
  } else {
    seleccion <- c(seleccion, list(
      list(row = 56, dimension = "Cobertura sanitaria", indicador = "Población total con cobertura sólo sistema público", unidad = "%"),
      list(row = 61, dimension = "Cobertura sanitaria", indicador = "Mujeres con cobertura sólo sistema público", unidad = "%"),
      list(row = 65, dimension = "Cobertura sanitaria", indicador = "Varones con cobertura sólo sistema público", unidad = "%")
    ))
  }

  filas_out <- rbindlist(lapply(seleccion, function(spec) {
    lbl_real <- labels[spec$row]
    vals_raw <- as.character(unlist(raw[spec$row, col_meta$col_idx]))
    vals_num <- suppressWarnings(as.numeric(vals_raw))
    dt <- copy(col_meta)
    vals_clean <- ifelse(is.na(vals_raw), "", vals_raw)
    dt[, `:=`(
      universo = universo,
      dimension = spec$dimension,
      indicador = spec$indicador,
      etiqueta_indec = lbl_real,
      valor = vals_num,
      valor_texto_original = vals_raw,
      es_no_significativo = str_detect(vals_clean, "^u\\b"),
      unidad = spec$unidad,
      cobertura_geografica = "Total 31 aglomerados urbanos (INDEC - EPH)",
      fuente = "INDEC, Encuesta Permanente de Hogares (Indicadores de condiciones de vida)"
    )]
    dt
  }))

  filas_out[, .(
    universo, dimension, indicador, etiqueta_indec,
    anio, semestre_num, periodo, periodo_orden,
    valor, valor_texto_original, es_no_significativo, unidad,
    cobertura_geografica, fuente
  )]
}

# Verificar que la fila 9 realmente corresponda a "Insuficiente" antes de extraer
test_hog <- suppressMessages(read_excel(ruta_eph, sheet = "Serie Hogares", col_names = FALSE))
if (!str_detect(tolower(as.character(test_hog[9, 1])), "insuficiente")) {
  stop("La estructura de filas de Serie Hogares cambió; verificar manualmente.")
}

det_dt <- rbindlist(list(
  extraer_hoja_eph(ruta_eph, "Serie Hogares", "Hogares"),
  extraer_hoja_eph(ruta_eph, "Serie Personas", "Personas")
))

saveRDS(det_dt, "data/processed/determinantes_eph_aglomerados.rds")
fwrite(det_dt, "data/processed/determinantes_eph_aglomerados.csv")

message("Determinantes EPH guardados: ", nrow(det_dt), " observaciones (", length(unique(det_dt$periodo)), " semestres).")
