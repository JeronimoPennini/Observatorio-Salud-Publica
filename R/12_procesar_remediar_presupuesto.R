# Procesa el extracto verificable de la tabla ONP y calcula promedios anuales
# del IPC nacional con las 12 observaciones mensuales publicadas por INDEC.
library(data.table)

pdf_onp <- "data/raw/onp_ejecucion_4totrim_2019.pdf"
extracto_path <- "data/manual/remediar_presupuesto_2018_2019_transcripcion.csv"
ipc_path <- "data/raw/indec_serie_ipc_divisiones.csv"
salida <- "data/processed/remediar_presupuesto_cus_medicamentos.rds"
if (!all(file.exists(c(pdf_onp, extracto_path, ipc_path)))) {
  stop("Faltan originales: ejecutar primero R/11_descargar_remediar_presupuesto.R y conservar la transcripción auditada.")
}

extracto <- fread(extracto_path, encoding = "UTF-8")
schema_extracto <- c("anio", "programa", "credito_vigente_millones", "devengado_millones",
                     "ejecucion_credito_pct", "pagina_pdf")
if (!identical(names(extracto), schema_extracto) ||
    !identical(sort(extracto$anio), c(2018L, 2019L)) ||
    anyDuplicated(extracto$anio) || any(!is.finite(extracto$devengado_millones))) {
  stop("Cambió el esquema o contenido del extracto ONP. Revisar contra la tabla oficial, página impresa 110.")
}
esperado <- data.table(anio = c(2018L, 2019L), credito = c(1952.4, 3944.7),
                       devengado = c(1780.7, 3550.9), ejecucion = c(91.2, 90.0))
setorder(extracto, anio)
if (!isTRUE(all.equal(extracto$credito_vigente_millones, esperado$credito)) ||
    !isTRUE(all.equal(extracto$devengado_millones, esperado$devengado)) ||
    !isTRUE(all.equal(extracto$ejecucion_credito_pct, esperado$ejecucion))) {
  stop("El extracto presupuestario difiere de los valores documentados de la tabla ONP.")
}

ipc <- fread(ipc_path, sep = ";", encoding = "Latin-1", dec = ",")
ipc <- ipc[Codigo == 0 & Descripcion == "NIVEL GENERAL" &
             Clasificador == "Nivel general y divisiones COICOP" & Region == "Nacional" &
             substr(as.character(Periodo), 1L, 4L) %in% c("2018", "2019"),
           .(anio = as.integer(substr(as.character(Periodo), 1L, 4L)),
             periodo = as.character(Periodo), indice = Indice_IPC)]
if (anyDuplicated(ipc$periodo) || any(!is.finite(ipc$indice)) ||
    any(ipc[, .N, by = anio]$N != 12L) || !setequal(unique(ipc$anio), c(2018L, 2019L))) {
  stop("La selección nacional de IPC no contiene exactamente 12 índices válidos por año.")
}
ipc_anual <- ipc[, .(ipc_promedio = mean(indice), meses_ipc = .N), by = anio]
setorder(ipc_anual, anio)
if (any(ipc_anual$meses_ipc != 12L)) stop("Falta algún mes en el IPC anual.")

datos <- merge(extracto, ipc_anual, by = "anio", all.x = TRUE)
ipc_destino <- datos[anio == 2019L, ipc_promedio]
datos[, factor_ipc_2018_a_2019 := ipc_destino / ipc_promedio]
datos[, devengado_pesos_promedio_2019_millones :=
        devengado_millones * factor_ipc_2018_a_2019]
datos[, variacion_real_vs_2018_pct :=
        (devengado_pesos_promedio_2019_millones /
           devengado_pesos_promedio_2019_millones[anio == 2018L] - 1) * 100]
datos[, `:=`(ipc_base_anio = 2018L, ipc_destino_anio = 2019L,
             fuente_presupuesto = "ONP, ejecución físico-financiera 4.º trimestre 2019, pág. impresa 110",
             fuente_ipc = "INDEC, serie_ipc_divisiones.csv; nivel general, región Nacional; promedio de 12 meses")]

saveRDS(datos, salida, compress = "xz")
message("Procesado: ", salida)
print(datos[, .(anio, credito_vigente_millones, devengado_millones, ipc_promedio,
                factor_ipc_2018_a_2019, devengado_pesos_promedio_2019_millones,
                variacion_real_vs_2018_pct)])
