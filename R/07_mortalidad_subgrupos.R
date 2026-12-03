# Tasas de subgrupos seleccionados, a partir de los códigos DEIS de tres caracteres.
library(data.table)
source("R/utils.R")

categorias <- fread(text = "cod_causa;grupo_padre;grupo_causa;rango_cie10;patron
isquemicas;circulatorias;Enfermedades isquémicas del corazón;I20–I25;^I2[0-5]$
cerebrovasculares;circulatorias;Enfermedades cerebrovasculares;I60–I69;^I6[0-9]$
hipertensivas;circulatorias;Enfermedades hipertensivas;I10–I15;^I1[0-5]$
pulmon;tumores_malignos;Tumores malignos de tráquea, bronquios y pulmón;C33–C34;^C3[34]$
colorrectal;tumores_malignos;Tumores malignos de colon, recto y ano;C18–C21;^C(1[89]|2[01])$
mama;tumores_malignos;Tumor maligno de mama;C50;^C50$
prostata;tumores_malignos;Tumor maligno de próstata;C61;^C61$
estomago;tumores_malignos;Tumor maligno de estómago;C16;^C16$
higado;tumores_malignos;Tumor maligno de hígado y vías biliares intrahepáticas;C22;^C22$
pancreas;tumores_malignos;Tumor maligno de páncreas;C25;^C25$
cuello_uterino;tumores_malignos;Tumor maligno de cuello uterino;C53;^C53$
rinon;tumores_malignos;Tumores malignos de riñón y uréter;C64–C66;^C6[4-6]$
vejiga;tumores_malignos;Tumor maligno de vejiga;C67;^C67$
sistema_nervioso;tumores_malignos;Tumores malignos de meninges, encéfalo y sistema nervioso central;C70–C72;^C7[0-2]$
leucemias;tumores_malignos;Leucemias;C91–C95;^C9[1-5]$
influenza_neumonia;respiratorias;Influenza y neumonía;J09–J18;^J(09|1[0-8])$
epoc;respiratorias;Enfermedad pulmonar obstructiva crónica;J40–J44;^J4[0-4]$
asma;respiratorias;Asma y estado asmático;J45–J46;^J4[56]$
tuberculosis;infecciosas;Tuberculosis;A15–A19;^A1[5-9]$
vih;infecciosas;Enfermedad por VIH;B20–B24;^B2[0-4]$
transporte;externas;Accidentes de transporte;V01–V99;^V(0[1-9]|[1-9][0-9])$
suicidios;externas;Lesiones autoinfligidas intencionalmente;X60–X84;^X([67][0-9]|8[0-4])$
agresiones;externas;Agresiones;X85–Y09;^(X(8[5-9]|9[0-9])|Y0[0-9])$
diabetes_tipo1;diabetes;Diabetes mellitus tipo 1;E10;^E10$
diabetes_tipo2;diabetes;Diabetes mellitus tipo 2;E11;^E11$
diabetes_no_especificada;diabetes;Diabetes mellitus no especificada;E14;^E14$",
sep = ";")
categorias[, orden := 10L + .I]

archivos <- file.path("data/raw", c("defunciones_2005_2022.csv", "defuncion2023.csv", "defuncion2024.csv"))
columnas <- c("anio", "jurisdiccion_de_residencia_id", "sexo_id", "grupo_edad", "cie10_causa_id", "cantidad")
deis <- rbindlist(lapply(archivos, fread, select = columnas, encoding = "UTF-8"), use.names = TRUE)
pob <- as.data.table(readRDS("data/processed/poblacion_limpia.rds"))
pesos <- as.data.table(pesos_oms_5_grupos())
provincias <- catalogo_provincias()$cod_prov

deis <- deis[anio %in% pob$anio & sexo_id %in% c(1L, 2L)]
deis[, cod_prov := sprintf("%02d", jurisdiccion_de_residencia_id)]
deis <- deis[cod_prov %in% provincias]
deis[, grupo_edad_5 := armonizar_edad_deis(grupo_edad)]
deis <- deis[grupo_edad_5 %in% pesos$grupo_edad_5]
deis[, sexo := fifelse(sexo_id == 1L, "Varones", "Mujeres")]
deis[, cie10 := toupper(trimws(cie10_causa_id))]
deis[, cod_causa := NA_character_]
for (i in seq_len(nrow(categorias))) {
  coincide <- grepl(categorias$patron[i], deis$cie10)
  stopifnot(all(is.na(deis$cod_causa[coincide])),
            all(clasificar_causa_cie10(unique(deis$cie10[coincide])) == categorias$grupo_padre[i]))
  deis[coincide, cod_causa := categorias$cod_causa[i]]
}

claves <- c("anio", "cod_prov", "sexo", "grupo_edad_5")
def <- deis[!is.na(cod_causa), .(defunciones = sum(cantidad)),
            by = .(anio, cod_prov, sexo, grupo_edad_5, cod_causa)]
nacional <- def[, .(defunciones = sum(defunciones)), by = .(anio, sexo, grupo_edad_5, cod_causa)]
nacional[, cod_prov := "00"]
def <- rbindlist(list(def, nacional), use.names = TRUE)
ambos <- def[, .(defunciones = sum(defunciones)), by = .(anio, cod_prov, grupo_edad_5, cod_causa)]
ambos[, sexo := "Ambos sexos"]
def <- rbindlist(list(def, ambos), use.names = TRUE)

base <- pob[rep(seq_len(nrow(pob)), each = nrow(categorias))]
base[, cod_causa := rep(categorias$cod_causa, times = nrow(pob))]
base <- merge(base, def, by = c(claves, "cod_causa"), all.x = TRUE)
base[is.na(defunciones), defunciones := 0L]
base <- merge(base, pesos, by = "grupo_edad_5")
tasas <- base[, {
  res <- calcular_tasas_estrato(defunciones, poblacion, peso_oms, multiplicador = 100000)
  list(fuente_pob = fuente_pob[1L], defunciones = res$defunciones,
       poblacion = round(res$poblacion), tasa_bruta = round(res$tasa_bruta, 2),
       tasa_ajustada = round(res$tasa_ajustada, 2), ic_inf = round(res$ic_inf, 2),
       ic_sup = round(res$ic_sup, 2))
}, by = .(anio, cod_prov, sexo, cod_causa)]

principales <- as.data.table(readRDS("data/processed/mortalidad_tasas.rds"))
tasas <- merge(tasas, categorias[, !"patron"], by = "cod_causa")
tasas <- merge(tasas, unique(principales[, .(cod_prov, nombre_prov, nombre_corto, region)]), by = "cod_prov")
sumas <- tasas[, .(subgrupos = sum(defunciones)), by = .(anio, cod_prov, sexo, grupo_padre)]
control <- merge(sumas, principales, by.x = c("anio", "cod_prov", "sexo", "grupo_padre"),
                 by.y = c("anio", "cod_prov", "sexo", "cod_causa"))
stopifnot(nrow(tasas) == uniqueN(principales[, .(anio, cod_prov, sexo)]) * nrow(categorias),
          nrow(control) == nrow(sumas), all(control$subgrupos <= control$defunciones))
saveRDS(tasas, "data/processed/mortalidad_subgrupos.rds")
