# Cálculo de tasas brutas y ajustadas por edad (método directo, estándar OMS 2000-2025)
# con intervalos de confianza del 95% (método Gamma de Fay & Feuer, 1997)

library(data.table)
library(dplyr)
source("R/utils.R")

def <- readRDS("data/processed/defunciones_limpias.rds")
pob <- readRDS("data/processed/poblacion_limpia.rds")
pesos <- as.data.table(pesos_oms_5_grupos())

# Unir defunciones, población y pesos estándar OMS
base <- merge(def, pob, by = c("anio", "cod_prov", "sexo", "grupo_edad_5"), all = FALSE)
stopifnot(nrow(base) == nrow(def))
base <- merge(base, pesos, by = "grupo_edad_5", all.x = TRUE)
stopifnot(!any(is.na(base$peso_oms)), !any(is.na(base$poblacion)), all(base$poblacion > 0))

# Calcular tasas por provincia/país, año, sexo y grupo de causa
setorder(base, anio, cod_prov, sexo, cod_causa, grupo_edad_5)

tasas <- base[, {
  res <- calcular_tasas_estrato(defunciones, poblacion, peso_oms, multiplicador = 100000)
  list(
    fuente_pob    = fuente_pob[1L],
    defunciones   = as.integer(res$defunciones),
    poblacion     = round(res$poblacion, 0),
    tasa_bruta    = round(res$tasa_bruta, 2),
    tasa_ajustada = round(res$tasa_ajustada, 2),
    ee_ajustada   = round(res$ee_ajustada, 3),
    ic_inf        = round(res$ic_inf, 2),
    ic_sup        = round(res$ic_sup, 2)
  )
}, by = .(anio, cod_prov, sexo, cod_causa)]

# Agregar metadatos de provincias y causas
cat_prov <- rbind(
  data.frame(
    cod_prov = "00",
    nombre_prov = "Total del país",
    nombre_corto = "Total País",
    region = "Nacional",
    stringsAsFactors = FALSE
  ),
  catalogo_provincias()
)
cat_causas <- catalogo_causas()

tasas <- merge(tasas, as.data.table(cat_prov), by = "cod_prov", all.x = TRUE)
tasas <- merge(tasas, as.data.table(cat_causas), by = "cod_causa", all.x = TRUE)

setorder(tasas, anio, cod_prov, sexo, orden)
setcolorder(tasas, c(
  "anio", "cod_prov", "nombre_prov", "nombre_corto", "region",
  "sexo", "cod_causa", "grupo_causa", "rango_cie10", "orden",
  "defunciones", "poblacion", "tasa_bruta", "tasa_ajustada",
  "ee_ajustada", "ic_inf", "ic_sup", "fuente_pob"
))

# -------------------------------------------------------------------------
# Tests automáticos de integridad y consistencia
# -------------------------------------------------------------------------
stopifnot(
  nrow(tasas) == 15L * 25L * 3L * 10L,
  !any(is.na(tasas$nombre_prov)),
  !any(is.na(tasas$grupo_causa)),
  !any(is.na(tasas$tasa_ajustada)),
  all(tasas$ic_inf <= tasas$tasa_ajustada + 0.01),
  all(tasas$tasa_ajustada <= tasas$ic_sup + 0.01)
)

# 1. Suma de causas 2..10 == Total para cada provincia, año y sexo
chk_tot <- merge(
  tasas[cod_causa != "total", .(suma_esp = sum(defunciones)), by = .(anio, cod_prov, sexo)],
  tasas[cod_causa == "total", .(total = defunciones), by = .(anio, cod_prov, sexo)],
  by = c("anio", "cod_prov", "sexo")
)
stopifnot(nrow(chk_tot) == 15L * 25L * 3L, all(chk_tot$suma_esp == chk_tot$total))

# 2. Suma de las 24 provincias == Total del país ("00")
chk_prov <- merge(
  tasas[cod_prov != "00", .(suma_prov = sum(defunciones)), by = .(anio, sexo, cod_causa)],
  tasas[cod_prov == "00", .(nacional = defunciones), by = .(anio, sexo, cod_causa)],
  by = c("anio", "sexo", "cod_causa")
)
stopifnot(all(chk_prov$suma_prov == chk_prov$nacional))

# 3. Ambos sexos == Varones + Mujeres
chk_sx <- dcast(tasas, anio + cod_prov + cod_causa ~ sexo, value.var = "defunciones")
stopifnot(all(chk_sx$`Ambos sexos` == chk_sx$Varones + chk_sx$Mujeres))

message("Todos los tests de consistencia de tasas aprobaron (11.250 filas).")

saveRDS(tasas, "data/processed/mortalidad_tasas.rds")
fwrite(tasas, "data/processed/mortalidad_tasas.csv")
message("Guardado: data/processed/mortalidad_tasas.rds y .csv")
