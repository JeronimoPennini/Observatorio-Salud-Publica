# Funciones auxiliares y tablas de referencia para el Observatorio de Salud Pública

#' Catálogo canónico de las 24 jurisdicciones de Argentina (códigos INDEC de 2 dígitos)
#'
#' Mantiene correspondencia exacta con los códigos censales de `geoAr::show_arg_codes()`.
#' @return data.frame con cod_prov, nombre_prov, nombre_corto y region.
catalogo_provincias <- function() {
  data.frame(
    cod_prov = c(
      "02", "06", "10", "14", "18", "22", "26", "30",
      "34", "38", "42", "46", "50", "54", "58", "62",
      "66", "70", "74", "78", "82", "86", "90", "94"
    ),
    nombre_prov = c(
      "Ciudad Autónoma de Buenos Aires",
      "Buenos Aires",
      "Catamarca",
      "Córdoba",
      "Corrientes",
      "Chaco",
      "Chubut",
      "Entre Ríos",
      "Formosa",
      "Jujuy",
      "La Pampa",
      "La Rioja",
      "Mendoza",
      "Misiones",
      "Neuquén",
      "Río Negro",
      "Salta",
      "San Juan",
      "San Luis",
      "Santa Cruz",
      "Santa Fe",
      "Santiago del Estero",
      "Tucumán",
      "Tierra del Fuego, Antártida e Islas del Atlántico Sur"
    ),
    nombre_corto = c(
      "CABA", "Buenos Aires", "Catamarca", "Córdoba",
      "Corrientes", "Chaco", "Chubut", "Entre Ríos",
      "Formosa", "Jujuy", "La Pampa", "La Rioja",
      "Mendoza", "Misiones", "Neuquén", "Río Negro",
      "Salta", "San Juan", "San Luis", "Santa Cruz",
      "Santa Fe", "Santiago del Estero", "Tucumán", "Tierra del Fuego"
    ),
    region = c(
      "Centro", "Centro", "NOA", "Centro",
      "NEA", "NEA", "Patagonia", "Centro",
      "NEA", "NOA", "Centro", "NOA",
      "Cuyo", "NEA", "Patagonia", "Patagonia",
      "NOA", "Cuyo", "Cuyo", "Patagonia",
      "Centro", "NOA", "NOA", "Patagonia"
    ),
    stringsAsFactors = FALSE
  )
}

#' Población estándar mundial de la OMS (2000-2025) en grupos quinquenales
#'
#' Fuente: Ahmad et al. (2001), "Age standardization of rates: a new WHO standard",
#' GPE Discussion Paper Series No. 31, OMS. Se normalizan los pesos publicados
#' (que suman 100,035%) para que totalicen exactamente 1.
#' @return data.frame con grupo_quinquenal, grupo_edad_deis, pct_oms y peso.
estandar_oms_2000_2025 <- function() {
  df <- data.frame(
    grupo_quinquenal = c(
      "0-4", "5-9", "10-14",
      "15-19", "20-24", "25-29", "30-34",
      "35-39", "40-44", "45-49", "50-54",
      "55-59", "60-64", "65-69", "70-74",
      "75-79", "80-84", "85-89", "90-94", "95-99", "100 y más"
    ),
    grupo_edad_5 = c(
      rep("01. 0 a 14", 3),
      rep("02. 15 a 34", 4),
      rep("03. 35 a 54", 4),
      rep("04. 55 a 74", 4),
      rep("05. 75 y más", 6)
    ),
    pct_oms = c(
      8.86, 8.69, 8.60,
      8.47, 8.22, 7.93, 7.61,
      7.15, 6.59, 6.04, 5.37,
      4.55, 3.72, 2.96, 2.21,
      1.52, 0.91, 0.44, 0.15, 0.04, 0.005
    ),
    stringsAsFactors = FALSE
  )
  df$peso <- df$pct_oms / sum(df$pct_oms)
  df
}

#' Pesos de la población estándar OMS (2000-2025) agregados a los 5 grupos etarios DEIS
#'
#' @return data.frame con grupo_edad_5 y peso_oms (suma exacta = 1).
pesos_oms_5_grupos <- function() {
  oms <- estandar_oms_2000_2025()
  agg <- stats::aggregate(peso ~ grupo_edad_5, data = oms, FUN = sum)
  names(agg)[2] <- "peso_oms"
  agg <- agg[order(agg$grupo_edad_5), ]
  rownames(agg) <- NULL
  stopifnot(abs(sum(agg$peso_oms) - 1) < 1e-12)
  agg
}

#' Armoniza la variable grupo_edad de DEIS a etiquetas estándar de 5 grupos
#'
#' @param x Vector de caracteres de `grupo_edad` del CSV DEIS.
#' @return Vector de caracteres armonizado (incluye "99. Sin especificar").
armonizar_edad_deis <- function(x) {
  dplyr::case_when(
    grepl("^01\\.", x) ~ "01. 0 a 14",
    grepl("^02\\.", x) ~ "02. 15 a 34",
    grepl("^03\\.", x) ~ "03. 35 a 54",
    grepl("^04\\.", x) ~ "04. 55 a 74",
    grepl("^05\\.", x) ~ "05. 75 y más",
    grepl("^06\\.", x) ~ "99. Sin especificar",
    TRUE ~ NA_character_
  )
}

#' Agrupa edades quinquenales numéricas (0, 5, ..., 100) en los 5 grupos DEIS
#'
#' @param edad_inicio Entero con el límite inferior del grupo quinquenal.
#' @return Vector de caracteres con el grupo etario armonizado.
agrupar_edad_quinquenal <- function(edad_inicio) {
  dplyr::case_when(
    edad_inicio >= 0 & edad_inicio <= 10  ~ "01. 0 a 14",
    edad_inicio >= 15 & edad_inicio <= 30 ~ "02. 15 a 34",
    edad_inicio >= 35 & edad_inicio <= 50 ~ "03. 35 a 54",
    edad_inicio >= 55 & edad_inicio <= 70 ~ "04. 55 a 74",
    edad_inicio >= 75                     ~ "05. 75 y más",
    TRUE ~ NA_character_
  )
}

#' Definición de los 10 grupos de causas CIE-10 del observatorio
#'
#' Las categorías 2 a 10 son mutuamente excluyentes y exhaustivas.
#' @return data.frame con cod_causa, grupo_causa, rango_cie10 y orden.
catalogo_causas <- function() {
  data.frame(
    cod_causa = c(
      "total", "circulatorias", "tumores_malignos", "respiratorias",
      "infecciosas", "externas", "diabetes", "covid19",
      "mal_definidas", "resto"
    ),
    grupo_causa = c(
      "Todas las causas",
      "Enfermedades del sistema circulatorio",
      "Tumores malignos",
      "Enfermedades del sistema respiratorio",
      "Enfermedades infecciosas y parasitarias",
      "Causas externas",
      "Diabetes mellitus",
      "COVID-19",
      "Causas mal definidas",
      "Resto de causas"
    ),
    rango_cie10 = c(
      "A00-Y98 (incluye códigos U)",
      "I00-I99",
      "C00-C97",
      "J00-J99",
      "A00-B99",
      "V01-Y98",
      "E10-E14",
      "U07.1, U07.2, U10.9 (excluye U12)",
      "R00-R99",
      "Resto de códigos CIE-10 válidos"
    ),
    orden = 1:10,
    stringsAsFactors = FALSE
  )
}

#' Clasifica códigos CIE-10 de 3 caracteres en las 9 categorías específicas mutuamente excluyentes
#'
#' @param codigo Vector de caracteres con códigos CIE-10 (ej. "I21", "u07").
#' @return Vector de caracteres con `cod_causa` (categorías 2 a 10).
clasificar_causa_cie10 <- function(codigo) {
  cod <- toupper(trimws(as.character(codigo)))
  letra <- substr(cod, 1, 1)
  num <- suppressWarnings(as.integer(substr(cod, 2, 3)))

  dplyr::case_when(
    letra == "I" & num >= 0 & num <= 99                   ~ "circulatorias",
    letra == "C" & num >= 0 & num <= 97                   ~ "tumores_malignos",
    letra == "J" & num >= 0 & num <= 99                   ~ "respiratorias",
    letra %in% c("A", "B") & num >= 0 & num <= 99         ~ "infecciosas",
    (letra == "V" & num >= 1 & num <= 99) |
      (letra %in% c("W", "X")) |
      (letra == "Y" & num >= 0 & num <= 98)               ~ "externas",
    letra == "E" & num >= 10 & num <= 14                  ~ "diabetes",
    cod %in% c("U07", "U10")                              ~ "covid19",
    letra == "R" & num >= 0 & num <= 99                   ~ "mal_definidas",
    !is.na(cod) & grepl("^[A-Z][0-9]{2}$", cod)           ~ "resto",
    TRUE ~ NA_character_
  )
}

#' Calcula tasa bruta y tasa ajustada por edad (método directo) con IC 95% Gamma (Fay & Feuer, 1997)
#'
#' @param defunciones Vector numérico de defunciones por estrato etario.
#' @param poblacion Vector numérico de población por estrato etario.
#' @param pesos Vector numérico de pesos estándar por estrato etario (deben sumar 1).
#' @param multiplicador Factor de escala (por defecto 100.000 habitantes).
#' @return Lista con defunciones_tot, poblacion_tot, tasa_bruta, tasa_ajustada, ee_ajustada, ic_inf, ic_sup.
calcular_tasas_estrato <- function(defunciones, poblacion, pesos, multiplicador = 100000) {
  stopifnot(
    length(defunciones) == length(poblacion),
    length(poblacion) == length(pesos),
    all(poblacion > 0),
    abs(sum(pesos) - 1) < 1e-8
  )

  d_tot <- sum(defunciones)
  p_tot <- sum(poblacion)
  tasa_bruta <- (d_tot / p_tot) * multiplicador

  tasas_esp <- defunciones / poblacion
  y <- sum(pesos * tasas_esp)
  v <- sum((pesos^2) * defunciones / (poblacion^2))
  w_max <- max(pesos / poblacion)

  if (d_tot == 0 || y == 0 || v == 0) {
    ic_inf <- 0
    ic_sup <- stats::qgamma(0.975, shape = 1, scale = w_max) * multiplicador
  } else {
    # Intervalo exacto basado en distribución Gamma (Fay & Feuer, 1997)
    ic_inf <- stats::qgamma(0.025, shape = (y^2) / v, scale = v / y) * multiplicador
    ic_sup <- stats::qgamma(
      0.975,
      shape = ((y + w_max)^2) / (v + w_max^2),
      scale = (v + w_max^2) / (y + w_max)
    ) * multiplicador
  }

  list(
    defunciones = d_tot,
    poblacion = p_tot,
    tasa_bruta = tasa_bruta,
    tasa_ajustada = y * multiplicador,
    ee_ajustada = sqrt(v) * multiplicador,
    ic_inf = ic_inf,
    ic_sup = ic_sup
  )
}
