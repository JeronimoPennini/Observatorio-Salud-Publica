library(data.table)
l21 <- fread("data/manual/listado_2021.csv", encoding = "UTF-8")
l26 <- fread("data/manual/listado_2026.csv", encoding = "UTF-8")
normaliza_dci <- function(x) {
  x <- iconv(x, from = "UTF-8", to = "ASCII//TRANSLIT")
  x <- toupper(gsub("[^A-Z0-9]+", " ", x))
  trimws(gsub(" +", " ", x))
}
l21[, dci_clave := normaliza_dci(principio_activo)]
l26[, dci_clave := normaliza_dci(principio_activo)]
l21[dci_clave == "ACIDO ACETIL SALICILICO ASPIRINA", dci_clave := "ASPIRINA"]
dci_comunes <- intersect(unique(l21$dci_clave), unique(l26$dci_clave))
dci_comunes_sin_aspirina <- setdiff(dci_comunes, "ASPIRINA")
cat("rows 2021", nrow(l21), "DCI 2021", uniqueN(l21$dci_clave), "rows 2026", nrow(l26), "\n")
cat("common", length(dci_comunes), "common without aspirin", length(dci_comunes_sin_aspirina), "new", uniqueN(l26[!dci_clave %in% dci_comunes, dci_clave]), "excluded", uniqueN(l21[!dci_clave %in% dci_comunes, dci_clave]), "\n")
print(dci_comunes)
