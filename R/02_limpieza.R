# Limpieza, armonización y validación de defunciones (DEIS) y población (INDEC)
# Produce archivos livianos en data/processed/

library(data.table)
library(dplyr)
library(tidyr)
library(readxl)
source("R/utils.R")

dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)

# -------------------------------------------------------------------------
# 1. Lectura de defunciones DEIS (2005-2024) y validación histórica nacional
# -------------------------------------------------------------------------
message("Leyendo archivos crudos de defunciones DEIS...")
deis_2005_2022 <- fread("data/raw/defunciones_2005_2022.csv", encoding = "UTF-8", na.strings = c("", "NA"))
deis_2023      <- fread("data/raw/defuncion2023.csv", encoding = "UTF-8", na.strings = c("", "NA"))
deis_2024      <- fread("data/raw/defuncion2024.csv", encoding = "UTF-8", na.strings = c("", "NA"))

deis_raw <- rbindlist(list(deis_2005_2022, deis_2023, deis_2024), use.names = TRUE)

# Validación contra serie histórica oficial DEIS 1914-2024
serie_hist <- readxl::read_excel("data/raw/deis_serie_historica_1914_2024.xlsx", sheet = 1)
serie_hist_nac <- data.table(
  anio = as.integer(format(as.Date(serie_hist$anio), "%Y")),
  deis_anuario_nacional = as.numeric(serie_hist[["república argentina"]])
)

totales_csv <- deis_raw[, .(csv_abierto_nacional = sum(cantidad, na.rm = TRUE)), by = anio][order(anio)]
validacion_nac <- merge(totales_csv, serie_hist_nac, by = "anio", all.x = TRUE)
validacion_nac[, diferencia := csv_abierto_nacional - deis_anuario_nacional]
stopifnot(all(validacion_nac$diferencia == 0))
message("Validación nacional 2005-2024 contra serie histórica DEIS: 0 diferencias.")

# Filtrar período de análisis con proyecciones disponibles (2010-2024)
deis <- deis_raw[anio >= 2010 & anio <= 2024]

# Armonizar variables clave
cat_prov <- catalogo_provincias()
deis[, cod_prov := sprintf("%02d", jurisdiccion_de_residencia_id)]
deis[, grupo_edad_5 := armonizar_edad_deis(grupo_edad)]
deis[, sexo := fifelse(
  sexo_id == 1L, "Varones",
  fifelse(sexo_id == 2L, "Mujeres", "Excluido")
)]
deis[, cod_causa := clasificar_causa_cie10(cie10_causa_id)]

# Verificar que ninguna causa y ninguna edad válida queden sin clasificar
stopifnot(!any(is.na(deis$cod_causa)), !any(is.na(deis$grupo_edad_5)))

# Verificar explícitamente que U12 NO cae en covid19
stopifnot(all(deis[toupper(trimws(cie10_causa_id)) == "U12"]$cod_causa == "resto"))
stopifnot(all(deis[toupper(trimws(cie10_causa_id)) %in% c("U07", "U10")]$cod_causa == "covid19"))

# Cuantificar exclusiones (marginales y secuenciales para evitar doble conteo)
deis[, prov_valida := cod_prov %in% cat_prov$cod_prov]
deis[, edad_valida := grupo_edad_5 != "99. Sin especificar"]
deis[, sexo_valido := sexo %in% c("Varones", "Mujeres")]

excluidas <- deis[, .(
  total_observado       = sum(cantidad),
  marg_prov_98_exterior = sum(cantidad[cod_prov == "98"]),
  marg_prov_99_sin_info = sum(cantidad[cod_prov == "99"]),
  marg_edad_sin_esp     = sum(cantidad[!edad_valida]),
  marg_sexo_indet_desc  = sum(cantidad[!sexo_valido]),
  excl_prov_desconocida = sum(cantidad[!prov_valida]),
  excl_edad_desconocida = sum(cantidad[prov_valida & !edad_valida]),
  excl_sexo_desconocido = sum(cantidad[prov_valida & edad_valida & !sexo_valido]),
  defunciones_validas   = sum(cantidad[prov_valida & edad_valida & sexo_valido])
), by = anio][order(anio)]

excluidas[, pct_excluidas := round(100 * (total_observado - defunciones_validas) / total_observado, 3)]
stopifnot(all(
  excluidas$total_observado -
    excluidas$excl_prov_desconocida -
    excluidas$excl_edad_desconocida -
    excluidas$excl_sexo_desconocido == excluidas$defunciones_validas
))

validacion_nac <- merge(
  validacion_nac,
  excluidas[, .(anio, defunciones_validas_tasas = defunciones_validas, pct_excluidas)],
  by = "anio",
  all.x = TRUE
)
fwrite(validacion_nac, "data/processed/validacion_nacional_deis.csv")
fwrite(excluidas, "data/processed/defunciones_excluidas.csv")

# Conservar solo registros válidos para el cálculo de tasas
deis_val <- deis[prov_valida & edad_valida & sexo_valido]

# Agregar por año, provincia, sexo, grupo etario y causa (categorías 2 a 10)
def_prov_esp <- deis_val[, .(defunciones = sum(cantidad)), by = .(anio, cod_prov, sexo, grupo_edad_5, cod_causa)]

# Completar grilla explícita (0 donde no hubo defunciones en una celda)
cat_causas_esp <- catalogo_causas()$cod_causa[catalogo_causas()$cod_causa != "total"]
edades_5 <- c("01. 0 a 14", "02. 15 a 34", "03. 35 a 54", "04. 55 a 74", "05. 75 y más")
grilla <- CJ(
  anio = 2010:2024,
  cod_prov = cat_prov$cod_prov,
  sexo = c("Varones", "Mujeres"),
  grupo_edad_5 = edades_5,
  cod_causa = cat_causas_esp
)
def_prov_esp <- merge(grilla, def_prov_esp, by = names(grilla), all.x = TRUE)
def_prov_esp[is.na(defunciones), defunciones := 0L]

# Calcular Total del país ("00") y "Ambos sexos"
def_nac_esp <- def_prov_esp[, .(defunciones = sum(defunciones)), by = .(anio, sexo, grupo_edad_5, cod_causa)]
def_nac_esp[, cod_prov := "00"]
def_all_esp <- rbindlist(list(def_prov_esp, def_nac_esp), use.names = TRUE)

def_ambos_esp <- def_all_esp[, .(defunciones = sum(defunciones)), by = .(anio, cod_prov, grupo_edad_5, cod_causa)]
def_ambos_esp[, sexo := "Ambos sexos"]
def_esp <- rbindlist(list(def_all_esp, def_ambos_esp), use.names = TRUE)

# Calcular "total" (Todas las causas) como suma de categorías 2 a 10 y contrastar contra suma directa
def_tot <- def_esp[, .(defunciones = sum(defunciones)), by = .(anio, cod_prov, sexo, grupo_edad_5)]
def_tot[, cod_causa := "total"]

# Test obligatorio: suma de categorías 2-10 == total directo para cada provincia, año y sexo
directo_prov <- deis_val[, .(def_directa = sum(cantidad)), by = .(anio, cod_prov, sexo)]
directo_nac  <- deis_val[, .(def_directa = sum(cantidad)), by = .(anio, sexo)][, cod_prov := "00"]
directo_all  <- rbindlist(list(directo_prov, directo_nac), use.names = TRUE)
directo_amb  <- directo_all[, .(def_directa = sum(def_directa)), by = .(anio, cod_prov)][, sexo := "Ambos sexos"]
directo_all  <- rbindlist(list(directo_all, directo_amb), use.names = TRUE)

check_causas <- merge(
  def_esp[, .(suma_2_a_10 = sum(defunciones)), by = .(anio, cod_prov, sexo)],
  directo_all,
  by = c("anio", "cod_prov", "sexo"),
  all = TRUE
)
check_causas[is.na(def_directa), def_directa := 0]
stopifnot(
  nrow(check_causas) == 15 * 25 * 3,
  all(check_causas$suma_2_a_10 == check_causas$def_directa)
)

# Verificar también Ambos sexos == Varones + Mujeres
check_sexo <- dcast(def_tot[, .(def = sum(defunciones)), by = .(anio, cod_prov, sexo)],
                    anio + cod_prov ~ sexo, value.var = "def")
stopifnot(all(check_sexo$`Ambos sexos` == check_sexo$Varones + check_sexo$Mujeres))
message("Test de partición exhaustiva (causas 2-10 == Total) y cierre por sexo: APROBADO.")

defunciones_limpias <- rbindlist(list(def_tot, def_esp), use.names = TRUE)
saveRDS(defunciones_limpias, "data/processed/defunciones_limpias.rds")

# -------------------------------------------------------------------------
# 2. Lectura y armonización de población INDEC (2010-2021 y 2022-2024)
# -------------------------------------------------------------------------
message("Procesando proyecciones INDEC 2010-2021 (base Censo 2010)...")
leer_hoja_c2_2010 <- function(ruta_xls, nombre_hoja, anios_objetivo = 2010:2021) {
  sh <- readxl::read_excel(ruta_xls, sheet = nombre_hoja, col_names = FALSE, .name_repair = "minimal")
  cod_prov <- substr(nombre_hoja, 1, 2)
  filas_header <- which(sh[[1]] == "Edad")
  edades_quinq <- c(
    "0-4", "5-9", "10-14", "15-19", "20-24", "25-29", "30-34",
    "35-39", "40-44", "45-49", "50-54", "55-59", "60-64", "65-69",
    "70-74", "75-79", "80-84", "85-89", "90-94", "95-99", "100 y más"
  )
  edad_inicio_vec <- seq(0L, 100L, by = 5L)

  out_list <- list()
  for (r0 in filas_header) {
    fila_anios <- unlist(sh[r0, ])
    cols_anios <- which(suppressWarnings(as.integer(fila_anios)) %in% anios_objetivo)
    if (length(cols_anios) == 0) next

    filas_edad <- (r0 + 5L):(r0 + 25L)
    etiquetas <- as.character(unlist(sh[filas_edad, 1]))
    stopifnot(identical(etiquetas, edades_quinq))

    for (c0 in cols_anios) {
      anio_val <- as.integer(sh[[r0, c0]])
      stopifnot(
        sh[[r0 + 1L, c0]] == "Ambos sexos",
        sh[[r0 + 1L, c0 + 1L]] == "Varones",
        sh[[r0 + 1L, c0 + 2L]] == "Mujeres"
      )
      out_list[[length(out_list) + 1L]] <- data.table(
        anio = anio_val,
        cod_prov = cod_prov,
        edad_inicio = rep(edad_inicio_vec, 2),
        sexo = rep(c("Varones", "Mujeres"), each = length(edad_inicio_vec)),
        poblacion = c(
          as.numeric(unlist(sh[filas_edad, c0 + 1L])),
          as.numeric(unlist(sh[filas_edad, c0 + 2L]))
        )
      )
    }
  }
  rbindlist(out_list)
}

hojas_c2 <- readxl::excel_sheets("data/raw/c2_proyecciones_prov_2010_2040.xls")
hojas_prov <- hojas_c2[grepl("^(0[26]|[1-9][0-9])-", hojas_c2)]
stopifnot(length(hojas_prov) == 24)

pob_2010_2021_q <- rbindlist(lapply(hojas_prov, function(h) {
  leer_hoja_c2_2010("data/raw/c2_proyecciones_prov_2010_2040.xls", h, 2010:2021)
}))

# Validar suma de las 24 provincias contra hoja "01-TOTAL DEL PAÍS"
pob_tot10_hoja <- leer_hoja_c2_2010("data/raw/c2_proyecciones_prov_2010_2040.xls", "01-TOTAL DEL PAÍS", 2010:2021)
chk_p10 <- merge(
  pob_2010_2021_q[, .(suma_prov = sum(poblacion)), by = .(anio, sexo)],
  pob_tot10_hoja[, .(total_hoja = sum(poblacion)), by = .(anio, sexo)],
  by = c("anio", "sexo")
)
stopifnot(all(abs(chk_p10$suma_prov - chk_p10$total_hoja) <= 1))

message("Procesando proyecciones INDEC 2022-2024 (base Censo 2022)...")
p22_raw <- fread("data/raw/proyecciones_jurisdicciones_2022_2040_base.csv", sep = ";", strip.white = TRUE)
p22 <- p22_raw[Fecha %in% 2022:2024]
p22[Poblacion == "-", Poblacion := "0"]
p22[, poblacion := as.numeric(gsub(",", ".", Poblacion))]
stopifnot(!any(is.na(p22$poblacion)))

# En la base CSV de proyecciones 2022-2040 del INDEC: Sexo 1 = Mujeres, Sexo 2 = Varones
p22[, sexo := fifelse(Sexo == 1L, "Mujeres", fifelse(Sexo == 2L, "Varones", NA_character_))]
stopifnot(!any(is.na(p22$sexo)))
p22[, cod_prov := sprintf("%02d", Jurisdiccion)]
p22[, anio := as.integer(Fecha)]
p22[, edad_inicio := as.integer(`Edad(q)`)]

# Validar Sexo 1/2 y totales 2022-2024 contra Cuadro 1.1 oficial (proyecciones_jurisdicciones_2022_2040_c1.xlsx)
c1_22 <- readxl::read_excel("data/raw/proyecciones_jurisdicciones_2022_2040_c1.xlsx",
                            sheet = "01-TOTAL DEL PAÍS", skip = 3, col_names = TRUE)
c1_22_sub <- as.data.table(c1_22)[Año %in% c("2022", "2023", "2024"), .(
  anio = as.integer(Año),
  Varones = as.numeric(Varones),
  Mujeres = as.numeric(Mujeres)
)]
c1_22_long <- melt(c1_22_sub, id.vars = "anio", variable.name = "sexo", value.name = "pob_c1")
chk_p22 <- merge(
  p22[, .(pob_csv = sum(poblacion)), by = .(anio, sexo)],
  c1_22_long,
  by = c("anio", "sexo")
)
stopifnot(all(abs(chk_p22$pob_csv - chk_p22$pob_c1) <= 5))
message("Validación de sexo y totales INDEC 2022-2024 contra Cuadro 1.1: APROBADA.")

pob_q <- rbindlist(list(
  pob_2010_2021_q[, .(anio, cod_prov, sexo, edad_inicio, poblacion)],
  p22[, .(anio, cod_prov, sexo, edad_inicio, poblacion)]
))

pob_q[, grupo_edad_5 := agrupar_edad_quinquenal(edad_inicio)]
stopifnot(!any(is.na(pob_q$grupo_edad_5)))

pob_prov <- pob_q[, .(poblacion = sum(poblacion)), by = .(anio, cod_prov, sexo, grupo_edad_5)]
pob_nac  <- pob_prov[, .(poblacion = sum(poblacion)), by = .(anio, sexo, grupo_edad_5)][, cod_prov := "00"]
pob_all  <- rbindlist(list(pob_prov, pob_nac), use.names = TRUE)

pob_ambos <- pob_all[, .(poblacion = sum(poblacion)), by = .(anio, cod_prov, grupo_edad_5)][, sexo := "Ambos sexos"]
poblacion_limpia <- rbindlist(list(pob_all, pob_ambos), use.names = TRUE)
poblacion_limpia[, fuente_pob := fifelse(anio <= 2021L, "INDEC base Censo 2010", "INDEC base Censo 2022")]

stopifnot(nrow(poblacion_limpia) == 15 * 25 * 3 * 5)
saveRDS(poblacion_limpia, "data/processed/poblacion_limpia.rds")
message("Limpieza y armonización completada con éxito.")
