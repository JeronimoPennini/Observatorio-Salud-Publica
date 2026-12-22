# Procesamiento reproducible de datos de exposición poblacional (Módulo 2 Remediar)
# Fuentes oficiales:
# - INDEC Censo 2022: c2022_tp_salud_c1.xlsx y 24 archivos c2022_*_salud_c2_*.xlsx
# - INDEC EPH: eph_indicadores_hogares_1_sem_2026.xls (31 aglomerados urbanos)
# - INDEC / MSAL: 4ª Encuesta Nacional de Factores de Riesgo (ENFR 2018), cuadros_definitivos_enfr_2018.xls

library(data.table)
library(readxl)
source("R/utils.R")

dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)
cat_prov <- catalogo_provincias()

# -------------------------------------------------------------------------
# 1. Censo 2022: Cobertura de salud total por provincia (Cuadro 1)
# -------------------------------------------------------------------------
c1_raw <- as.data.table(read_excel(
  "data/raw/remediar/c2022_tp_salud_c1.xlsx",
  sheet = "Cobertura de salud N°1",
  col_names = FALSE,
  .name_repair = "minimal"
))
names(c1_raw) <- c("cod", "jurisdiccion", "pob_total", "obra_social_prepaga", "plan_estatal", "solo_publico")

c1_clean <- c1_raw[trimws(jurisdiccion) == "Total" | grepl("^[0-9]+$", trimws(cod))]
c1_clean[, jurisdiccion_norm := trimws(sub("\\s*\\([0-9]+\\)$", "", trimws(jurisdiccion)))]
# Mapear por nombre canónico porque el Cuadro 1 oficial de INDEC tiene invertidos
# los códigos 90 (Tierra del Fuego) y 94 (Tucumán) respecto al catálogo estándar.
mapa_c1_prov <- c(
  "Total" = "00",
  stats::setNames(cat_prov$cod_prov, cat_prov$nombre_prov)
)
c1_clean[, cod_prov := unname(mapa_c1_prov[jurisdiccion_norm])]
stopifnot(!any(is.na(c1_clean$cod_prov)), length(unique(c1_clean$cod_prov)) == 25L)
c1_clean[, jurisdiccion := trimws(jurisdiccion)]
cols_num <- c("pob_total", "obra_social_prepaga", "plan_estatal", "solo_publico")
for (cn in cols_num) c1_clean[, (cn) := as.numeric(get(cn))]

c1_clean[, sin_os_prepaga := solo_publico + plan_estatal]
c1_clean[, pct_solo_publico := round(100 * solo_publico / pob_total, 2)]
c1_clean[, pct_sin_os_prepaga := round(100 * sin_os_prepaga / pob_total, 2)]
c1_clean[, pct_plan_estatal := round(100 * plan_estatal / pob_total, 2)]
c1_clean[, pct_os_prepaga := round(100 * obra_social_prepaga / pob_total, 2)]

# Verificar cierre exacto: suma de 24 provincias == Total nacional
chk_c1 <- c1_clean[cod_prov != "00", .(
  s_tot = sum(pob_total),
  s_os = sum(obra_social_prepaga),
  s_pe = sum(plan_estatal),
  s_sp = sum(solo_publico)
)]
tot_c1 <- c1_clean[cod_prov == "00"]
stopifnot(
  nrow(c1_clean[cod_prov != "00"]) == 24L,
  chk_c1$s_tot == tot_c1$pob_total,
  chk_c1$s_os == tot_c1$obra_social_prepaga,
  chk_c1$s_pe == tot_c1$plan_estatal,
  chk_c1$s_sp == tot_c1$solo_publico
)
message("Censo 2022 Cuadro 1 validado: 24 jurisdicciones suman exactamente Total del país.")

# -------------------------------------------------------------------------
# 2. Censo 2022: Mujeres de 15 a 49 años y población 18+ por provincia (Cuadros 2.x)
# -------------------------------------------------------------------------
archivos_c2 <- list.files("data/raw/remediar", pattern = "^c2022_.*_salud_c2_[0-9]+\\.xlsx$", full.names = TRUE)
stopifnot(length(archivos_c2) == 24L)

extraer_c2_prov <- function(ruta) {
  shs <- excel_sheets(ruta)
  sh <- shs[grepl("Cuadro|Cobertura", shs, ignore.case = TRUE)][1]
  dt <- as.data.table(read_excel(ruta, sheet = sh, col_names = FALSE, .name_repair = "minimal"))
  titulo <- as.character(dt[2, 1])
  # El nombre de jurisdicción viene después de "Cuadro 2.X. " y antes de ". Población"
  nom_raw <- sub("^Cuadro\\s+2\\.[0-9]+\\.\\s*", "", titulo)
  nom_raw <- sub("\\.\\s*Población.*$", "", nom_raw)

  # Identificar inicio de bloque "Mujeres / femenino" y "Varones / masculino"
  idx_muj <- which(grepl("^Mujeres\\s*/\\s*femenino", dt[[1]], ignore.case = TRUE))[1]
  idx_var <- which(grepl("^Varones\\s*/\\s*masculino", dt[[1]], ignore.case = TRUE))[1]
  stopifnot(!is.na(idx_muj), !is.na(idx_var), idx_muj < idx_var)

  names(dt) <- c("etiqueta", "tot", "os_prep", "plan_est", "solo_pub")
  for (cn in c("tot", "os_prep", "plan_est", "solo_pub")) {
    dt[, (cn) := suppressWarnings(as.numeric(gsub("-", "0", as.character(get(cn)))))]
  }

  # Fila "Total" general (primera aparición debajo de cabecera)
  idx_tot <- which(trimws(dt$etiqueta) == "Total")[1]
  tot_row <- dt[idx_tot]

  # Bloque Mujeres 15-49 (7 grupos quinquenales: 15-19 a 45-49)
  edades_15_49 <- c("15-19", "20-24", "25-29", "30-34", "35-39", "40-44", "45-49")
  muj_bloque <- dt[(idx_muj + 1L):(idx_var - 1L)]
  muj_15_49 <- muj_bloque[trimws(etiqueta) %in% edades_15_49]
  stopifnot(nrow(muj_15_49) == 7L)

  data.table(
    titulo_cuadro = nom_raw,
    c2_pob_total = tot_row$tot,
    c2_solo_publico = tot_row$solo_pub,
    muj_15_49_total = sum(muj_15_49$tot, na.rm = TRUE),
    muj_15_49_os_prep = sum(muj_15_49$os_prep, na.rm = TRUE),
    muj_15_49_plan_est = sum(muj_15_49$plan_est, na.rm = TRUE),
    muj_15_49_solo_publico = sum(muj_15_49$solo_pub, na.rm = TRUE)
  )
}

c2_list <- rbindlist(lapply(archivos_c2, extraer_c2_prov))

# Emparejar por población total exacta con Cuadro 1 (y verificar nombre)
c2_merged <- merge(
  c1_clean[cod_prov != "00", .(cod_prov, jurisdiccion, pob_total, solo_publico)],
  c2_list,
  by.x = c("pob_total", "solo_publico"),
  by.y = c("c2_pob_total", "c2_solo_publico"),
  all = TRUE
)
stopifnot(nrow(c2_merged) == 24L, !any(is.na(c2_merged$cod_prov)), !any(is.na(c2_merged$muj_15_49_total)))

# Contrastar suma nacional de mujeres 15-49 contra c2022_tp_salud_c2.xlsx
tp_c2 <- as.data.table(read_excel("data/raw/remediar/c2022_tp_salud_c2.xlsx", sheet = "Cuadro 2", col_names = FALSE, .name_repair = "minimal"))
names(tp_c2) <- c("etiqueta", "tot", "os_prep", "plan_est", "solo_pub")
idx_m_tp <- which(grepl("^Mujeres\\s*/\\s*femenino", tp_c2$etiqueta, ignore.case = TRUE))[1]
idx_v_tp <- which(grepl("^Varones\\s*/\\s*masculino", tp_c2$etiqueta, ignore.case = TRUE))[1]
m_tp <- tp_c2[(idx_m_tp + 1L):(idx_v_tp - 1L)][trimws(etiqueta) %in% c("15-19", "20-24", "25-29", "30-34", "35-39", "40-44", "45-49")]
stopifnot(
  sum(as.numeric(m_tp$tot)) == sum(c2_merged$muj_15_49_total),
  sum(as.numeric(m_tp$solo_pub)) == sum(c2_merged$muj_15_49_solo_publico)
)
message("Censo 2022 Mujeres 15-49 validado: suma de 24 provincias coincide exactamente con Total del país.")

c2_merged[, muj_15_49_sin_os_prepaga := muj_15_49_solo_publico + muj_15_49_plan_est]
c2_merged[, pct_muj_15_49_solo_publico := round(100 * muj_15_49_solo_publico / muj_15_49_total, 2)]
c2_merged[, pct_muj_15_49_sin_os_prepaga := round(100 * muj_15_49_sin_os_prepaga / muj_15_49_total, 2)]

# Fila Total País para mujeres 15-49
nac_muj <- data.table(
  cod_prov = "00",
  muj_15_49_total = sum(c2_merged$muj_15_49_total),
  muj_15_49_os_prep = sum(c2_merged$muj_15_49_os_prep),
  muj_15_49_plan_est = sum(c2_merged$muj_15_49_plan_est),
  muj_15_49_solo_publico = sum(c2_merged$muj_15_49_solo_publico),
  muj_15_49_sin_os_prepaga = sum(c2_merged$muj_15_49_sin_os_prepaga)
)
nac_muj[, pct_muj_15_49_solo_publico := round(100 * muj_15_49_solo_publico / muj_15_49_total, 2)]
nac_muj[, pct_muj_15_49_sin_os_prepaga := round(100 * muj_15_49_sin_os_prepaga / muj_15_49_total, 2)]

c2_all <- rbindlist(list(
  nac_muj,
  c2_merged[, .(cod_prov, muj_15_49_total, muj_15_49_os_prep, muj_15_49_plan_est,
                muj_15_49_solo_publico, muj_15_49_sin_os_prepaga,
                pct_muj_15_49_solo_publico, pct_muj_15_49_sin_os_prepaga)]
), use.names = TRUE)

censo_prov <- merge(
  c1_clean[, .(cod_prov, pob_total, obra_social_prepaga, plan_estatal, solo_publico,
               sin_os_prepaga, pct_solo_publico, pct_sin_os_prepaga, pct_plan_estatal, pct_os_prepaga)],
  c2_all,
  by = "cod_prov"
)

# -------------------------------------------------------------------------
# 3. ENFR 2018 (4ª Edición): Prevalencias provinciales por autorreporte (18+ años)
# -------------------------------------------------------------------------
limpiar_txt <- function(x) {
  x <- gsub("\u00a0", " ", as.character(x))
  trimws(x)
}

mapa_enfr_prov <- c(
  "Total" = "00",
  "CABA" = "02",
  "Buenos Aires" = "06",
  "Catamarca" = "10",
  "Córdoba" = "14",
  "Corrientes" = "18",
  "Chaco" = "22",
  "Chubut" = "26",
  "Entre Ríos" = "30",
  "Formosa" = "34",
  "Jujuy" = "38",
  "La Pampa" = "42",
  "La Rioja" = "46",
  "Mendoza" = "50",
  "Misiones" = "54",
  "Neuquén" = "58",
  "Río Negro" = "62",
  "Salta" = "66",
  "San Juan" = "70",
  "San Luis" = "74",
  "Santa Cruz" = "78",
  "Santa Fe" = "82",
  "Santiago del Estero" = "86",
  "Tucumán" = "90",
  "Tierra del Fuego" = "94"
)

extraer_cuadro_enfr <- function(hoja, prefijo) {
  dt <- as.data.table(read_excel("data/raw/remediar/cuadros_definitivos_enfr_2018.xls",
                                 sheet = hoja, col_names = FALSE, .name_repair = "minimal"))
  dt <- dt[, 1:3]
  names(dt) <- c("unidad", "pct", "cv")
  dt[, unidad := limpiar_txt(unidad)]
  dt <- dt[unidad %in% names(mapa_enfr_prov)]
  dt[, cod_prov := unname(mapa_enfr_prov[unidad])]
  dt[, (paste0(prefijo, "_pct")) := round(as.numeric(pct), 2)]
  dt[, (paste0(prefijo, "_cv")) := round(as.numeric(cv), 2)]
  out <- dt[, c("cod_prov", paste0(prefijo, "_pct"), paste0(prefijo, "_cv")), with = FALSE]
  stopifnot(nrow(out) == 25L, !any(is.na(out[[2]])))
  out
}

enfr_hta       <- extraer_cuadro_enfr("Cuadro 8.3", "enfr_hta")
enfr_hta_tto   <- extraer_cuadro_enfr("Cuadro 8.5", "enfr_hta_tto")
enfr_dbt       <- extraer_cuadro_enfr("Cuadro 7.3", "enfr_dbt")
enfr_dbt_tto   <- extraer_cuadro_enfr("Cuadro 7.5", "enfr_dbt_tto")
enfr_col       <- extraer_cuadro_enfr("Cuadro 9.3", "enfr_col")
enfr_col_tto   <- extraer_cuadro_enfr("Cuadro 9.5", "enfr_col_tto")
enfr_tabaco    <- extraer_cuadro_enfr("Cuadro 2.1", "enfr_tabaco")

enfr_list <- list(enfr_hta, enfr_hta_tto, enfr_dbt, enfr_dbt_tto, enfr_col, enfr_col_tto, enfr_tabaco)
enfr_all <- Reduce(function(x, y) merge(x, y, by = "cod_prov", all = TRUE), enfr_list)

# -------------------------------------------------------------------------
# 4. Unir catálogo canónico + Censo 2022 + ENFR 2018
# -------------------------------------------------------------------------
cat_all <- rbind(
  data.frame(
    cod_prov = "00",
    nombre_prov = "Total del país",
    nombre_corto = "Total País",
    region = "Nacional",
    stringsAsFactors = FALSE
  ),
  cat_prov
)

exposicion_prov <- Reduce(
  function(x, y) merge(x, y, by = "cod_prov", all = TRUE),
  list(as.data.table(cat_all), censo_prov, enfr_all)
)
setorder(exposicion_prov, cod_prov)
stopifnot(nrow(exposicion_prov) == 25L)

saveRDS(exposicion_prov, "data/processed/remediar_exposicion_prov.rds")
fwrite(exposicion_prov, "data/processed/remediar_exposicion_prov.csv")

# -------------------------------------------------------------------------
# 5. EPH (31 aglomerados urbanos): serie semestral de cobertura médica
# -------------------------------------------------------------------------
eph_raw <- as.data.table(read_excel(
  "data/raw/remediar/eph_indicadores_hogares_1_sem_2026.xls",
  sheet = "Serie Personas",
  col_names = FALSE,
  .name_repair = "minimal"
))

anios_row <- trimws(gsub("\\([0-9]+\\)", "", as.character(unlist(eph_raw[3, -1]))))
sem_row   <- trimws(gsub("\\([0-9]+\\)", "", as.character(unlist(eph_raw[4, -1]))))
anios_row[anios_row == "" | anios_row == "NA"] <- NA_character_
# Propagar año hacia la derecha (celdas combinadas en Excel)
for (j in seq_along(anios_row)) {
  if (is.na(anios_row[j]) && j > 1L) anios_row[j] <- anios_row[j - 1L]
}
sem_row <- ifelse(grepl("1", sem_row), "1° sem.", ifelse(grepl("2", sem_row), "2° sem.", sem_row))
periodos <- paste0(anios_row, " (", sem_row, ")")

idx_cob <- which(limpiar_txt(eph_raw[[1]]) == "Cobertura Médica")[1]
idx_os  <- idx_cob + 2L
idx_sp  <- idx_cob + 3L
stopifnot(
  grepl("Obra social", limpiar_txt(eph_raw[[1]][idx_os]), ignore.case = TRUE),
  grepl("sistema público", limpiar_txt(eph_raw[[1]][idx_sp]), ignore.case = TRUE)
)

# Extraer también desglose por sexo y edad (Mujeres, Varones, Hasta 17, 18 a 64, 65+)
idx_muj_sp <- idx_cob + 8L
idx_var_sp <- idx_cob + 12L
idx_17_sp <- idx_cob + 17L
idx_64_sp <- idx_cob + 21L
idx_65_sp <- idx_cob + 25L

eph_serie <- data.table(
  orden = seq_along(periodos),
  periodo = periodos,
  anio = as.integer(gsub("[^0-9]", "", anios_row)),
  semestre = trimws(as.character(sem_row)),
  total_personas_aglomerados = as.numeric(unlist(eph_raw[6, -1])),
  pct_obra_social_prepaga = round(as.numeric(unlist(eph_raw[idx_os, -1])), 1),
  pct_solo_sistema_publico = round(as.numeric(unlist(eph_raw[idx_sp, -1])), 1),
  pct_mujeres_solo_pub = round(as.numeric(unlist(eph_raw[idx_muj_sp, -1])), 1),
  pct_varones_solo_pub = round(as.numeric(unlist(eph_raw[idx_var_sp, -1])), 1),
  pct_hasta_17_solo_pub = round(as.numeric(unlist(eph_raw[idx_17_sp, -1])), 1),
  pct_18_64_solo_pub = round(as.numeric(unlist(eph_raw[idx_64_sp, -1])), 1),
  pct_65_mas_solo_pub = round(as.numeric(unlist(eph_raw[idx_65_sp, -1])), 1)
)
eph_serie <- eph_serie[!is.na(pct_solo_sistema_publico)]
stopifnot(nrow(eph_serie) >= 15L)

saveRDS(eph_serie, "data/processed/remediar_eph_serie.rds")
fwrite(eph_serie, "data/processed/remediar_eph_serie.csv")

message("Módulo 2 procesado: remediar_exposicion_prov (25 filas) y remediar_eph_serie (", nrow(eph_serie), " semestres).")
