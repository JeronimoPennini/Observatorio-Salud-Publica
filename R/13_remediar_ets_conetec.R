# Descarga y procesamiento reproducible del repositorio oficial de informes
# de Evaluación de Tecnologías Sanitarias (CONETEC - Ministerio de Salud)
# Fuente verificada en https://www.argentina.gob.ar/salud/publicaciones-ets
# (hoja pública "Informes" embebida en la página oficial).

suppressPackageStartupMessages({
  library(data.table)
  library(stringr)
})

dir.create("data/raw/ets", recursive = TRUE, showWarnings = FALSE)
dir.create("data/manual", recursive = TRUE, showWarnings = FALSE)
dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)

url_conetec_csv <- paste0(
  "https://docs.google.com/spreadsheets/d/",
  "1B7CeK7pPmLpWPNwZT1MeiZmQjBVGFG7X4O6BEkra-n4/",
  "gviz/tq?tqx=out:csv&sheet=Informes"
)
ruta_raw <- "data/raw/ets/conetec_informes.csv"

descargado <- tryCatch({
  utils::download.file(url_conetec_csv, destfile = ruta_raw, mode = "wb", quiet = TRUE)
  TRUE
}, error = function(e) {
  message("Aviso: no se pudo descargar la hoja de CONETEC (", conditionMessage(e), ").")
  FALSE
})

if (!file.exists(ruta_raw) && file.exists("data/raw/ben_test/conetec_informes.csv")) {
  file.copy("data/raw/ben_test/conetec_informes.csv", ruta_raw, overwrite = TRUE)
}

if (!file.exists(ruta_raw)) {
  stop("No se encontró el archivo fuente de CONETEC en ", ruta_raw)
}

raw_dt <- fread(ruta_raw, encoding = "UTF-8")
if (ncol(raw_dt) < 5) {
  stop("Esquema inesperado en conetec_informes.csv")
}

setnames(
  raw_dt,
  old = names(raw_dt)[1:5],
  new = c("tipo_raw", "titulo_raw", "publicacion_fecha", "fecha_orden_raw", "url_pdf")
)

limpiar_texto <- function(x) {
  x <- str_replace_all(x, "[\uf0e4\u0099]", "™")
  x <- str_replace_all(x, "\\s+", " ")
  str_trim(x)
}

clasificar_tipo <- function(tipo) {
  t_low <- str_to_lower(tipo)
  fifelse(
    str_detect(t_low, "ultrarr[aá]pido.*raem"), "Informe ultrarrápido RAEM",
    fifelse(
      str_detect(t_low, "ultrarr[aá]pido"), "Informe ultrarrápido",
      fifelse(
        str_detect(t_low, "r[aá]pido"), "Informe rápido",
        fifelse(
          str_detect(t_low, "completo"), "Informe completo de ETS",
          fifelse(
            str_detect(t_low, "ap[eé]ndice"), "Apéndice / actualización",
            "Informe de ETS"
          )
        )
      )
    )
  )
}

# Regla determinística y transparente sobre el título original:
# Si contiene " para " o " en ", separa tecnología y problema de salud sin inferir ni inventar datos.
extraer_tecnologia <- function(titulo) {
  t_clean <- limpiar_texto(titulo)
  idx_para <- str_locate(t_clean, regex("\\s+para\\s+", ignore_case = TRUE))
  idx_en <- str_locate(t_clean, regex("\\s+en\\s+", ignore_case = TRUE))

  out <- rep("Ver título (sin separador explícito)", length(t_clean))
  for (i in seq_along(t_clean)) {
    p_start <- idx_para[i, "start"]
    e_start <- idx_en[i, "start"]
    corte <- suppressWarnings(min(c(p_start, e_start), na.rm = TRUE))
    if (is.finite(corte) && corte > 3) {
      cand <- str_trim(substr(t_clean[i], 1, corte - 1))
      if (!str_detect(str_to_lower(cand), "^(revisi[oó]n|evaluaci[oó]n|eficacia|uso|utilizaci[oó]n)")) {
        out[i] <- cand
      } else {
        out[i] <- cand
      }
    }
  }
  out
}

extraer_problema <- function(titulo) {
  t_clean <- limpiar_texto(titulo)
  idx_para <- str_locate(t_clean, regex("\\s+para\\s+(el\\s+tratamiento\\s+de\\s+|la\\s+|el\\s+)?", ignore_case = TRUE))
  idx_en <- str_locate(t_clean, regex("\\s+en\\s+(pacientes\\s+con\\s+|adultos\\s+con\\s+|ni[nñ]os\\s+con\\s+)?", ignore_case = TRUE))

  out <- t_clean
  for (i in seq_along(t_clean)) {
    p_end <- idx_para[i, "end"]
    e_end <- idx_en[i, "end"]
    pos <- suppressWarnings(min(c(p_end, e_end), na.rm = TRUE))
    if (is.finite(pos) && pos < nchar(t_clean[i])) {
      out[i] <- str_trim(substr(t_clean[i], pos + 1, nchar(t_clean[i])))
    }
  }
  out
}

clasificar_area <- function(titulo) {
  t_low <- str_to_lower(titulo)
  fifelse(
    str_detect(t_low, "c[aá]ncer|carcinoma|melanoma|leucemia|linfoma|mieloma|tumor|sarcoma|met[aá]stasis|glioma|hepatocarcinoma|gist|prost[aá]t|mama|pulm[oó]n|colorrectal"),
    "Oncología y oncohematología",
    fifelse(
      str_detect(t_low, "covid|sars|viruela|s[ií]mica|infecci|antiviral|vacuna|vih|hepatitis"),
      "Enfermedades infecciosas y emergencias",
      fifelse(
        str_detect(t_low, "gaucher|fabry|pompe|mucopolisacaridosis|acondroplasia|ame|atrofia muscular|fibrosis qu[ií]stica|hemofilia|distrofia|raquitismo|hunter|hurler|batten|poco frecuente|hu[eé]rfan"),
        "Enfermedades poco frecuentes / genéticas",
        fifelse(
          str_detect(t_low, "esclerosis|alzheimer|parkinson|epilepsia|migra[nñ]a|miastenia|neurol|depresi|esquizofrenia"),
          "Neurología y salud mental",
          fifelse(
            str_detect(t_low, "cardio|hipertensi|diabetes|colesterol|hipercolesterolemia|insuficiencia card|renal|metab[oó]lic"),
            "Cardiometabólicas y renales",
            "Otras áreas clínicas / dispositivos"
          )
        )
      )
    )
  )
}

ets_dt <- raw_dt[, .(
  id_ets = sprintf("CONETEC-%03d", .I),
  tipo_informe_original = limpiar_texto(tipo_raw),
  tipo_evaluacion = clasificar_tipo(tipo_raw),
  titulo = limpiar_texto(titulo_raw),
  tecnologia = extraer_tecnologia(titulo_raw),
  problema_salud = extraer_problema(titulo_raw),
  area_clinica = clasificar_area(titulo_raw),
  institucion_evaluadora = "CONETEC (Ministerio de Salud de la Nación)",
  jurisdiccion = "Nacional",
  publicacion_fecha = limpiar_texto(publicacion_fecha),
  fecha_orden = as.Date(limpiar_texto(fecha_orden_raw), format = "%d/%m/%Y"),
  url_pdf = str_trim(url_pdf),
  url_fuente_oficial = "https://www.argentina.gob.ar/salud/publicaciones-ets",
  fecha_descarga = Sys.Date()
)]

ets_dt[, anio_pub := suppressWarnings(as.integer(str_extract(publicacion_fecha, "20[12][0-9]")))]
ets_dt[, fecha_orden_valida := !is.na(fecha_orden) & fecha_orden >= as.Date("2018-01-01") & fecha_orden <= as.Date("2030-12-31")]
ets_dt[, anio := fifelse(!is.na(anio_pub), anio_pub, fifelse(fecha_orden_valida, as.integer(format(fecha_orden, "%Y")), NA_integer_))]
ets_dt[fecha_orden_valida == FALSE, fecha_orden := as.Date(NA)]
ets_dt[, c("anio_pub", "fecha_orden_valida") := NULL]
ets_dt <- ets_dt[!is.na(titulo) & nzchar(titulo)]
setorder(ets_dt, -anio, -fecha_orden, id_ets, na.last = TRUE)

fwrite(ets_dt, "data/manual/ets_argentina.csv")
saveRDS(ets_dt, "data/processed/ets_argentina.rds")

message("ETS CONETEC procesadas: ", nrow(ets_dt), " informes (", min(ets_dt$anio, na.rm = TRUE), "-", max(ets_dt$anio, na.rm = TRUE), ").")
