# Approximate bootstrap confidence intervals for EPH health coverage.
# CODUSU (dwelling) is used as the identifiable cluster and AGLOMERADO as stratum.
# PONDERA is used; weights are not recalibrated in each replicate.
library(data.table)

read_individual <- function(zip, member_pattern) {
  if (!file.exists(zip)) {
    dir.create(dirname(zip), recursive = TRUE, showWarnings = FALSE)
    url <- paste0("https://www.indec.gob.ar/ftp/cuadros/menusuperior/eph/", basename(zip))
    download.file(url, zip, mode = "wb", quiet = TRUE)
  }
  if (!file.exists(zip)) stop("Missing EPH microdata: ", zip)
  tmp <- tempfile("eph_zip_")
  dir.create(tmp)
  members <- unzip(zip, list = TRUE)$Name
  member <- members[grepl(member_pattern, basename(members), ignore.case = TRUE)][1]
  if (is.na(member)) stop("Individual file not found in ", zip)
  unzip(zip, files = member, exdir = tmp)
  fread(file.path(tmp, member), sep = ";", na.strings = c("", "NA"),
        select = c("CODUSU", "AGLOMERADO", "CH08", "PONDERA"))
}

estimate_semester <- function(files, label, B = 2000L) {
  d <- rbindlist(lapply(files, function(f) read_individual(f$zip, f$pattern)))
  valid_codes <- c(1L, 2L, 3L, 4L, 9L, 12L, 13L, 23L, 123L)
  d <- d[CH08 %in% valid_codes & !is.na(PONDERA) & PONDERA > 0]
  # CH08=3: public plans/insurance; CH08=4: no paid or deducted coverage.
  d[, public_only := as.integer(CH08 %in% c(3L, 4L))]
  d <- d[CH08 != 9L]
  d[, `:=`(AGLOMERADO = as.character(AGLOMERADO), CODUSU = as.character(CODUSU))]
  clusters <- d[, .(num = sum(PONDERA * public_only), den = sum(PONDERA)),
                by = .(AGLOMERADO, CODUSU)]
  estimate <- 100 * sum(clusters$num) / sum(clusters$den)

  set.seed(20261203)
  strata <- split(clusters, clusters$AGLOMERADO)
  reps <- numeric(B)
  for (b in seq_len(B)) {
    num <- den <- 0
    for (h in strata) {
      n <- nrow(h)
      selected <- sample.int(n, n, replace = TRUE)
      num <- num + sum(h$num[selected])
      den <- den + sum(h$den[selected])
    }
    reps[b] <- 100 * num / den
  }
  ci <- unname(quantile(reps, c(.025, .975), names = FALSE, type = 6))
  data.table(periodo = label, porcentaje = estimate, ic_inf = ci[1], ic_sup = ci[2],
    viviendas = nrow(clusters), replicas = B,
    metodo = "Bootstrap por vivienda (CODUSU), estratificado por aglomerado, PONDERA; sin recalibracion")
}

results <- rbindlist(list(
  estimate_semester(list(
    list(zip = "data/raw/remediar/EPH_usu_3_Trim_2022_txt.zip", pattern = "usu_individual_T322.*$"),
    list(zip = "data/raw/remediar/EPH_usu_4_Trim_2022_txt.zip", pattern = "usu_individual_T422.*$")
  ), "2022 2S"),
  estimate_semester(list(
    list(zip = "data/raw/remediar/EPH_usu_1_Trim_2026_txt.zip", pattern = "usu_individual_T126\\.txt$"),
    list(zip = "data/raw/remediar/EPH_usu_2_Trim_2026_txt.zip", pattern = "usu_individual_T226\\.txt$")
  ), "2026 1S")
))
fwrite(results, "data/processed/remediar_eph_ic.csv")
print(results)
