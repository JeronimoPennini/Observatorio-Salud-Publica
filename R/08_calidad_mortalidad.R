# Resume la calidad observable en los datos procesados de mortalidad.
# Los indicadores provinciales usan los casos válidos para el cálculo de tasas;
# la tabla nacional conserva las exclusiones marginales y secuenciales de DEIS.

library(data.table)

raiz <- if (dir.exists("data/processed")) "." else ".."
tasas <- as.data.table(readRDS(file.path(raiz, "data/processed/mortalidad_tasas.rds")))
exclusiones <- fread(file.path(raiz, "data/processed/defunciones_excluidas.csv"))

stopifnot(
  all(c("anio", "cod_prov", "sexo", "cod_causa", "defunciones") %in% names(tasas)),
  all(c("anio", "total_observado", "marg_prov_98_exterior", "marg_prov_99_sin_info",
        "marg_edad_sin_esp", "marg_sexo_indet_desc", "excl_prov_desconocida",
        "excl_edad_desconocida", "excl_sexo_desconocido", "defunciones_validas",
        "pct_excluidas") %in% names(exclusiones))
)

base <- tasas[sexo == "Ambos sexos" & cod_prov != "00" & cod_causa %in% c("total", "mal_definidas"),
              .(anio, cod_prov, nombre_prov, cod_causa, defunciones)]
provincia <- dcast(base, anio + cod_prov + nombre_prov ~ cod_causa,
                   value.var = "defunciones", fill = 0)
setnames(provincia, c("total", "mal_definidas"), c("defunciones_validas", "defunciones_r00_r99"))
provincia[, pct_r00_r99 := fifelse(defunciones_validas > 0,
                                    100 * defunciones_r00_r99 / defunciones_validas, NA_real_)]
setorder(provincia, nombre_prov, anio)

fwrite(provincia, file.path(raiz, "data/processed/calidad_mortalidad_provincia.csv"))
fwrite(exclusiones, file.path(raiz, "data/processed/calidad_mortalidad_nacional.csv"))
message("Calidad procesada: proporción R00-R99 provincial y exclusiones nacionales anuales.")
