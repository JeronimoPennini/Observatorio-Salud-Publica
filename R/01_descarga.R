# Descarga reproducible de fuentes oficiales para el módulo de mortalidad
# Fuentes:
# - DEIS (Ministerio de Salud): datos.salud.gob.ar (defunciones 2005-2024 y serie histórica)
# - INDEC: Proyecciones de población por provincia (base Censo 2010 y base Censo 2022)
# - geoAr / Política Argentina: polígonos provinciales simplificados

dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)
dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)

descargar_si_falta <- function(url, destino, descripcion) {
  if (file.exists(destino) && file.info(destino)$size > 0) {
    message("Ya existe: ", destino, " (", descripcion, ")")
    return(invisible(destino))
  }
  message("Descargando ", descripcion, " -> ", destino)
  ok <- tryCatch({
    utils::download.file(url, destfile = destino, mode = "wb", quiet = FALSE)
    TRUE
  }, error = function(e) {
    warning("download.file falló para ", url, ": ", e$message, " — intentando con curl.")
    FALSE
  })
  if (!ok || !file.exists(destino) || file.info(destino)$size == 0) {
    status <- system2("curl", args = c("-fSL", "-o", shQuote(destino), shQuote(url)))
    if (status != 0) stop("No se pudo descargar: ", url)
  }
  invisible(destino)
}

recursos <- list(
  list(
    url = "https://datos.salud.gob.ar/dataset/27c588e8-43d0-411a-a40c-7ecc563c2c9f/resource/ccf688f4-db38-4b0f-86f3-c99341ac52ad/download/defunciones-ocurridas-y-registradas-en-la-republica-argentina-entre-los-anos-2005-2022.csv",
    destino = "data/raw/defunciones_2005_2022.csv",
    desc = "DEIS Defunciones 2005-2022"
  ),
  list(
    url = "https://datos.salud.gob.ar/dataset/27c588e8-43d0-411a-a40c-7ecc563c2c9f/resource/e71b36a0-a68b-4bb5-a969-0a25929785bb/download/defuncion2023.csv",
    destino = "data/raw/defuncion2023.csv",
    desc = "DEIS Defunciones 2023"
  ),
  list(
    url = "https://datos.salud.gob.ar/dataset/27c588e8-43d0-411a-a40c-7ecc563c2c9f/resource/28e2aef4-c536-43bc-a098-0bdfb9d7933c/download/defuncion2024.csv",
    destino = "data/raw/defuncion2024.csv",
    desc = "DEIS Defunciones 2024"
  ),
  list(
    url = "https://datos.salud.gob.ar/dataset/76ce7d19-921d-4d17-bb20-73c1fe55f07e/resource/a73d215a-3bf2-45d9-9fbf-ed1e1a32fd8e/download/serie-historica-defunciones-ocurridas-argentina-jurisdiccion-1914-2024.xlsx",
    destino = "data/raw/deis_serie_historica_1914_2024.xlsx",
    desc = "DEIS Serie histórica por jurisdicción 1914-2024 (validación)"
  ),
  list(
    url = "https://www.indec.gob.ar/ftp/cuadros/poblacion/c2_proyecciones_prov_2010_2040.xls",
    destino = "data/raw/c2_proyecciones_prov_2010_2040.xls",
    desc = "INDEC Proyecciones provinciales por sexo y edad quinquenal 2010-2040 (base Censo 2010)"
  ),
  list(
    url = "https://www.indec.gob.ar/ftp/cuadros/poblacion/c1_proyecciones_prov_2010_2040.xls",
    destino = "data/raw/c1_proyecciones_prov_2010_2040.xls",
    desc = "INDEC Proyecciones provinciales totales 2010-2040 (base Censo 2010)"
  ),
  list(
    url = "https://www.indec.gob.ar/ftp/cuadros/poblacion/proyecciones_jurisdicciones_2022_2040_base.csv",
    destino = "data/raw/proyecciones_jurisdicciones_2022_2040_base.csv",
    desc = "INDEC Proyecciones provinciales por sexo y edad quinquenal 2022-2040 (base Censo 2022)"
  ),
  list(
    url = "https://www.indec.gob.ar/ftp/cuadros/poblacion/proyecciones_jurisdicciones_2022_2040_c1.xlsx",
    destino = "data/raw/proyecciones_jurisdicciones_2022_2040_c1.xlsx",
    desc = "INDEC Proyecciones provinciales totales 2022-2040 (validación)"
  ),
  list(
    url = "https://raw.githubusercontent.com/politicaargentina/data_warehouse/master/geoAr/data/provincias_simplified.geojson",
    destino = "data/raw/provincias_geoar.geojson",
    desc = "Polígonos provinciales simplificados (geoAr)"
  )
)

for (r in recursos) {
  descargar_si_falta(r$url, r$destino, r$desc)
}

# Guardar polígonos con nombres canónicos en RDS liviano para render rápido en Quarto
library(sf)
source("R/utils.R")
geo <- sf::read_sf("data/raw/provincias_geoar.geojson")
cat_prov <- catalogo_provincias()
geo_limpio <- dplyr::left_join(geo, cat_prov, by = c("codprov_censo" = "cod_prov")) |>
  dplyr::rename(cod_prov = codprov_censo)
stopifnot(nrow(geo_limpio) == 24, !any(is.na(geo_limpio$nombre_prov)))
saveRDS(geo_limpio, "data/processed/provincias_geo.rds")

message("Descarga y preparación de geometrías completada con éxito.")
