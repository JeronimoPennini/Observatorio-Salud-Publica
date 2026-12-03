# Generación reproducible de los listados oficiales de medicamentos esenciales
# Resoluciones MS 3424/2021 (128 ítems) y MS 1447/2026 (6 ítems DCI)
# Fuentes descargadas del Boletín Oficial de la República Argentina (anexos PDF oficiales)

dir.create("data/manual", recursive = TRUE, showWarnings = FALSE)

etiqueta_grupo_atc <- function(codigo) {
  letra <- substr(codigo, 1, 1)
  mapa <- c(
    "A" = "A - Tracto alimentario y metabolismo",
    "B" = "B - Sangre y órganos hematopoyéticos",
    "C" = "C - Sistema cardiovascular",
    "D" = "D - Dermatológicos",
    "G" = "G - Sistema genitourinario y hormonas sexuales",
    "H" = "H - Preparados hormonales sistémicos (excl. sexuales e insulinas)",
    "J" = "J - Antiinfecciosos para uso sistémico",
    "M" = "M - Sistema musculoesquelético",
    "N" = "N - Sistema nervioso",
    "P" = "P - Productos antiparasitarios, insecticidas y repelentes",
    "R" = "R - Sistema respiratorio",
    "S" = "S - Órganos de los sentidos"
  )
  unname(mapa[letra])
}

fuente_2021 <- "Resolución MS 3424/2021 (Anexo I IF-2021-71437038-APN-DNMYTS#MS, BORA 03/12/2021)"
fuente_2026 <- "Resolución MS 1447/2026 (Anexo IF-2026-74566510-APN-DNMYTS#MS, BORA 15/10/2026)"

items_2021 <- list(
  c("ACICLOVIR", "COMPRIMIDO 400 mg", "J05AB01", "Infecciones virales (herpes)"),
  c("ÁCIDO ACETIL SALICÍLICO –ASPIRINA-", "COMPRIMIDO 100 mg", "B01AC06", "Prevención cardiovascular (antiagregante)"),
  c("ÁCIDO FÓLICO", "COMPRIMIDO 1 mg", "B03BB01", "Anemia megaloblástica / prevención embarazo"),
  c("ACIDO FUSÍDICO", "CREMA DÉRMICA 2%", "D06AX01", "Infecciones cutáneas bacterianas"),
  c("ÁCIDO VALPROICO", "JARABE 250 mg/5ml", "N03AG01", "Epilepsia / trastorno bipolar"),
  c("ALBENDAZOL", "COMPRIMIDO 400 mg", "P02CA03", "Parasitosis intestinales (helmintiasis)"),
  c("ALLOPURINOL", "COMPRIMIDO RANURADO 300 mg", "M04AA01", "Hiperuricemia / gota"),
  c("AMIODARONA", "COMPRIMIDO RANURADO 200 mg", "C01BD01", "Arritmias cardíacas"),
  c("AMLODIPINA", "COMPRIMIDO 5 mg", "C08CA01", "Hipertensión arterial / angina de pecho"),
  c("AMOXICILINA", "COMPRIMIDO 500 mg", "J01CA04", "Infecciones bacterianas"),
  c("AMOXICILINA", "SUSPENSIÓN 500 mg/5 ml", "J01CA04", "Infecciones bacterianas"),
  c("AMOXICILINA + ÁCIDO CLAVULÁNICO", "COMPRIMIDO 875 mg de amoxicilina + 125 mg de ác. clavulánico", "J01CR02", "Infecciones bacterianas"),
  c("AMOXICILINA + ÁCIDO CLAVULÁNICO", "SUSPENSIÓN 400 mg de amoxicilina + 57 mg de ác. clavulánico / 5 ml", "J01CR02", "Infecciones bacterianas"),
  c("ATENOLOL", "COMPRIMIDO RANURADO 50 mg", "C07AB03", "Hipertensión arterial / cardiopatía isquémica"),
  c("AZITROMICINA", "COMPRIMIDO 500 mg", "J01FA10", "Infecciones bacterianas"),
  c("AZITROMICINA", "SUSPENSIÓN 200 mg/5ml", "J01FA10", "Infecciones bacterianas"),
  c("BENZNIDAZOL", "COMPRIMIDO DISGREGABLE 12,5 mg", "P01CA02", "Enfermedad de Chagas"),
  c("BENZNIDAZOL", "COMPRIMIDO 50 mg", "P01CA02", "Enfermedad de Chagas"),
  c("BENZNIDAZOL", "COMPRIMIDO 100 mg", "P01CA02", "Enfermedad de Chagas"),
  c("BETAMETASONA", "SOLUCIÓN ORAL 0,5 a 0,6 mg/ml", "H02AB01", "Procesos inflamatorios / respiratorios agudos"),
  c("BETAMETASONA (Valerato)", "CREMA DÉRMICA 0,1%", "D07AC01", "Dermatitis / afecciones inflamatorias cutáneas"),
  c("BISOPROLOL FUMARATO", "COMPRIMIDOS RECUBIERTOS 5 mg", "C07AB07", "Hipertensión arterial / insuficiencia cardíaca"),
  c("BUDESONIDE", "AEROSOL BRONQUIAL 200 mcg / dosis", "R03BA02", "Asma / EPOC"),
  c("BUDESONIDE + FORMOTEROL", "AEROSOL BRONQUIAL 160 + 4,5 mcg / dosis", "R03AK07", "Asma / EPOC"),
  c("CALCIO (como sales de citrato o carbonato)", "COMPRIMIDOS 500 a 1000 mg de Calcio elemental", "A12AA", "Déficit de calcio / prevención preeclampsia y salud ósea"),
  c("CARBAMAZEPINA", "COMPRIMIDO RANURADO 200 mg", "N03AF01", "Epilepsia / neuralgia / trastorno bipolar"),
  c("CARVEDILOL", "COMPRIMIDO RANURADO 6,25 mg", "C07AG02", "Insuficiencia cardíaca / hipertensión arterial"),
  c("CARVEDILOL", "COMPRIMIDO RANURADO 25 mg", "C07AG02", "Insuficiencia cardíaca / hipertensión arterial"),
  c("CEFALEXINA", "COMPRIMIDO 500 mg", "J01DB01", "Infecciones bacterianas"),
  c("CEFALEXINA", "SUSPENSIÓN 500 mg/5ml", "J01DB01", "Infecciones bacterianas"),
  c("CEFTRIAXONA", "POLVO PARA INYECTABLE 1 g", "J01DD04", "Infecciones bacterianas graves / ITS"),
  c("CIPROFLOXACINA", "COMPRIMIDO 500 mg", "J01MA02", "Infecciones bacterianas / urinarias"),
  c("CIPROFLOXACINA + HIDROCORTISONA", "SOLUCIÓN ÓTICA 0,2 % de ciprofloxacina + 1% de hidrocortisona", "S02CA03", "Otitis externa bacteriana"),
  c("CLINDAMICINA", "CÁPSULA 300 mg", "J01FF01", "Infecciones bacterianas"),
  c("CLOTRIMAZOL", "CREMA DÉRMICA 1%", "D01AC01", "Micosis cutáneas"),
  c("CLOTRIMAZOL", "ÓVULO O COMPRIMIDO VAGINAL 100 mg", "G01AF02", "Candidiasis vulvovaginal"),
  c("CLOTRIMAZOL", "ÓVULO O COMPRIMIDO VAGINAL 200 mg", "G01AF02", "Candidiasis vulvovaginal"),
  c("DESOGESTREL", "COMPRIMIDO 0,075 mg", "G03AC09", "Anticoncepción"),
  c("DEXAMETASONA", "SOLUCIÓN INYECTABLE 8 mg / 2 ml", "H02AB02", "Procesos inflamatorios agudos / urgencias"),
  c("DIFENHIDRAMINA", "SOLUCIÓN ORAL 12,5 mg/5ml", "R06AA02", "Alergias / reacciones de hipersensibilidad"),
  c("DIVALPROATO DE SODIO", "COMPRIMIDO 500 mg", "N03AG01", "Epilepsia / trastorno bipolar"),
  c("DOXICICLINA", "COMPRIMIDO 100 mg", "J01AA02", "Infecciones bacterianas / ITS"),
  c("ENALAPRIL", "COMPRIMIDO RANURADO 10 mg", "C09AA02", "Hipertensión arterial / insuficiencia cardíaca"),
  c("ERITROMICINA", "SOLUCIÓN OFTÁLMICA 50 mg / 5 ml", "S01AA17", "Infecciones oculares (conjuntivitis bacteriana)"),
  c("ESPIRANOLACTONA", "COMPRIMIDO 25 mg", "C03DA01", "Insuficiencia cardíaca / hipertensión arterial"),
  c("ESTRADIOL VALERATO", "COMPRIMIDO RECUBIERTO 2 mg", "G03CA03", "Terapia hormonal / salud sexual y reproductiva"),
  c("ESTREPTOMICINA", "POLVO PARA INYECTABLE 1 g", "J01GA01", "Tuberculosis"),
  c("ETAMBUTOL", "COMPRIMIDO 400 mg", "J04AK02", "Tuberculosis"),
  c("ETINILESTRADIOL + GESTODENO", "COMPRIMIDO 0,020 mg de etinilestradiol + 0,075 mg de gestodeno", "G03AA10", "Anticoncepción"),
  c("ETINILESTRADIOL + LEVONORGESTREL", "COMPRIMIDO 0,03 mg de etinilestradiol + 0,15 mg de levonorgestrel", "G03AA07", "Anticoncepción"),
  c("ETONOGESTREL", "IMPLANTE SUBDÉRMICO 68 mg", "G03AC08", "Anticoncepción"),
  c("FENITOINA", "COMPRIMIDO O CÁPSULA 100 mg", "N03AB02", "Epilepsia"),
  c("FLUCONAZOL", "COMPRIMIDO 150 mg", "J02AC01", "Micosis (candidiasis y otras)"),
  c("FURAZOLIDONA", "SUSPENSIÓN 16,5 mg/5ml", "A07AX03", "Infecciones intestinales / giardiasis"),
  c("FUROSEMIDA", "COMPRIMIDO RANURADO 40 mg", "C03CA01", "Insuficiencia cardíaca / hipertensión arterial / edemas"),
  c("GLICLAZIDA", "COMPRIMIDO DE LIBERACIÓN MODIFICADA 60 mg", "A10BB09", "Diabetes mellitus tipo 2"),
  c("HIDROCLOROTIAZIDA", "COMPRIMIDO RANURADO 25 mg", "C03AA03", "Hipertensión arterial"),
  c("HIERRO (como sulfato ferroso)", "SOLUCIÓN ORAL 12,5 g / 100ml", "B03AA07", "Anemia ferropénica"),
  c("HIERRO (como sulfato o fumarato ferroso) + ÁCIDO FÓLICO", "COMPRIMIDO O CÁPSULA 60 a 130 mg de hierro elemental + ácido fólico 400 a 1200 mcg", "B03AD", "Anemia ferropénica / embarazo"),
  c("HIERRO (como fumarato, polimaltosato o sulfato)", "COMPRIMIDO O CÁPSULA 60 a 130 mg", "B03AA", "Anemia ferropénica"),
  c("HIOSCINA (butilescopolamina)", "COMPRIMIDO O GRAGEA 10 mg", "A03BB01", "Espasmos y cólicos gastrointestinales"),
  c("HOMATROPINA (metilbromuro)", "COMPRIMIDO O GRAGEA 4 mg", "A03BB06", "Espasmos y cólicos gastrointestinales"),
  c("IBUPROFENO", "COMPRIMIDO O CÁPSULA 400 mg", "M01AE01", "Dolor / fiebre / inflamación"),
  c("IBUPROFENO", "SUSPENSIÓN 100 mg/5ml", "M01AE01", "Dolor / fiebre / inflamación"),
  c("IPRATROPIO BROMURO", "SOLUCIÓN PARA NEBULIZAR 25 mg / 100 ml", "R03BB01", "Asma / EPOC / broncoespasmo"),
  c("ISONIAZIDA", "COMPRIMIDO 100 mg", "J04AC01", "Tuberculosis"),
  c("ISONIAZIDA", "COMPRIMIDO 300 mg", "J04AC01", "Tuberculosis"),
  c("ISONIAZIDA+RIFAMPICINA", "COMPRIMIDO 150 mg de isoniazida + 300 mg de rifampicina", "J04AM02", "Tuberculosis"),
  c("ISONIAZIDA + RIFAMPICINA + PIRAZINAMIDA", "COMPRIMIDO 75 mg de isoniazida + 150 de rifampicina + 400 de pirazinamida", "J04AM05", "Tuberculosis"),
  c("ISOSORBIDE DINITRATO", "COMPRIMIDO SUBLINGÜAL 5 mg", "C01DA08", "Cardiopatía isquémica / angina de pecho"),
  c("LABETALOL", "COMPRIMIDO RANURADO 200 mg", "C07AG01", "Hipertensión arterial (incl. hipertensión gestacional)"),
  c("LEVODOPA + CARBIDOPA", "COMPRIMIDO RANURADO 250 mg de levodopa + 25 mg de carbidopa", "N04BA02", "Enfermedad de Parkinson"),
  c("LEVONORGESTREL", "COMPRIMIDO 0,03 mg", "G03AC03", "Anticoncepción"),
  c("LEVONORGESTREL", "COMPRIMIDO 0,75 mg", "G03AD01", "Anticoncepción de emergencia"),
  c("LEVONORGESTREL", "COMPRIMIDO 1,50 mg", "G03AD01", "Anticoncepción de emergencia"),
  c("LEVONORGESTREL (Sistema de liberación Intrauterino)", "INSERTO INTRAUTERINO 52 mg", "G02BA03", "Anticoncepción / sangrado menstrual abundante"),
  c("LEVOTIROXINA", "COMPRIMIDO 25 mcg", "H03AA01", "Hipotiroidismo"),
  c("LEVOTIROXINA", "COMPRIMIDO 50 mcg", "H03AA01", "Hipotiroidismo"),
  c("LEVOTIROXINA", "COMPRIMIDO 100 mcg", "H03AA01", "Hipotiroidismo"),
  c("LOPERAMIDA", "COMPRIMIDO 2 mg", "A07DA03", "Diarrea aguda / crónica no infecciosa"),
  c("LORATADINA", "COMPRIMIDO 10 mg", "R06AX13", "Alergias / rinitis alérgica"),
  c("LORATADINA", "JARABE 1 mg/ml", "R06AX13", "Alergias / rinitis alérgica"),
  c("LOSARTAN", "COMPRIMIDO 50 mg", "C09CA01", "Hipertensión arterial / insuficiencia cardíaca"),
  c("MEBENDAZOL", "COMPRIMIDO RANURADO 200 mg", "P02CA01", "Parasitosis intestinales (helmintiasis)"),
  c("MEBENDAZOL", "SUSPENSIÓN ORAL 100 mg/5ml", "P02CA01", "Parasitosis intestinales (helmintiasis)"),
  c("MEDROXIPROGESTERONA ACETATO", "SOLUCIÓN INYECTABLE 150 mg/ml", "G03AC06", "Anticoncepción"),
  c("MEPREDNISONA", "COMPRIMIDO RANURADO 4 mg", "H02AB15", "Procesos inflamatorios / autoinmunes / respiratorios"),
  c("MEPREDNISONA", "COMPRIMIDO RANURADO 8 mg", "H02AB15", "Procesos inflamatorios / autoinmunes / respiratorios"),
  c("METFORMINA", "COMPRIMIDO RANURADO 500 mg", "A10BA02", "Diabetes mellitus tipo 2"),
  c("METFORMINA", "COMPRIMIDO RANURADO 1000 mg", "A10BA02", "Diabetes mellitus tipo 2"),
  c("METFORMINA", "COMPRIMIDO DE LIBERACIÓN PROLONGADA 850 mg", "A10BA02", "Diabetes mellitus tipo 2"),
  c("METILDOPA", "COMPRIMIDO 500 mg", "C02AB01", "Hipertensión arterial (incl. hipertensión gestacional)"),
  c("METOCLOPRAMIDA", "SOLUCIÓN ORAL 0.20%", "A03FA01", "Náuseas y vómitos"),
  c("METOCLOPRAMIDA", "SOLUCIÓN ORAL 0.50%", "A03FA01", "Náuseas y vómitos"),
  c("METRONIDAZOL", "COMPRIMIDO RANURADO 500 mg", "P01AB01", "Infecciones parasitarias y bacterianas anaerobias"),
  c("METRONIDAZOL", "SOLUCIÓN ORAL 125 mg/5ml", "P01AB01", "Infecciones parasitarias y bacterianas anaerobias"),
  c("METRONIDAZOL", "ÓVULO O COMPRIMIDO VAGINAL 500 mg", "G01AF01", "Vaginosis bacteriana / tricomoniasis"),
  c("MICONAZOL", "CREMA DÉRMICA 2%", "D01AC02", "Micosis cutáneas"),
  c("MICONAZOL", "ÓVULO O COMPRIMIDO VAGINAL 400 mg", "G01AF04", "Candidiasis vulvovaginal"),
  c("MISOPROSTOL", "COMPRIMIDOS VAGINALES 200 mcg", "G02AD06", "Salud sexual y reproductiva (Ley 27.610 / obstetricia)"),
  c("NICOTINA", "PARCHES 21 mg/día", "N07BA01", "Cesación tabáquica"),
  c("NIFURTIMOX", "COMPRIMIDO 120 mg", "P01CC01", "Enfermedad de Chagas"),
  c("NISTATINA", "SUSPENSIÓN ORAL 100.000 UI/ml", "A07AA02", "Candidiasis oral / digestiva"),
  c("NITROFURANTOINA", "COMPRIMIDO 100 mg", "J01XE01", "Infecciones urinarias"),
  c("NORETISTERONA ENANTATO + ESTRADIOL VALERATO", "SOLUCIÓN INYECTABLE 50 mg de noretisterona + 5 mg de estradiol", "G03AA", "Anticoncepción"),
  c("NORFLOXACINA", "COMPRIMIDO 400 mg", "J01MA06", "Infecciones urinarias / bacterianas"),
  c("OMEPRAZOL", "COMPRIMIDO 20 mg", "A02BC01", "Enfermedad ácido-péptica / reflujo gastroesofágico"),
  c("PARACETAMOL", "COMPRIMIDO 500 mg", "N02BE01", "Dolor / fiebre"),
  c("PARACETAMOL", "SOLUCIÓN ORAL 100mg/ml", "N02BE01", "Dolor / fiebre"),
  c("PENICILINA G BENZATÍNICA", "POLVO PARA INYECTABLE 2.400.000 UI", "J01CE08", "Sífilis / prevención fiebre reumática / infecciones estreptocócicas"),
  c("PERMETRINA", "CREMA FLUIDA 5%", "P03AC04", "Escabiosis (sarna) / ectoparasitosis"),
  c("PIRAZINAMIDA", "COMPRIMIDO 250 mg", "J04AK01", "Tuberculosis"),
  c("PIRAZINAMIDA", "COMPRIMIDO 400 mg", "J04AK01", "Tuberculosis"),
  c("POLIVITAMÍNICO: VITAMINAS A, C Y D", "SOLUCIÓN ORAL Vitamina A (3000 a 5000 UI) + vitamina C (50 a 80 mg) + vitamina D (400 a 1000 UI) cada 0,6 ml - Sin flúor", "A11JA", "Suplementación vitamínica pediátrica"),
  c("PREDNISONA", "COMPRIMIDO RANURADO 5 mg", "H02AB07", "Procesos inflamatorios / autoinmunes / respiratorios"),
  c("PROGESTERONA MICRONIZADA", "CÁPSULAS BLANDAS 200 mg", "G03DA04", "Salud sexual y reproductiva / obstetricia"),
  c("RIFAMPICINA", "COMPRIMIDO 300 mg", "J04AB02", "Tuberculosis"),
  c("RIFAMPICINA", "JARABE 100 mg/5 ml", "J04AB02", "Tuberculosis"),
  c("ROSUVASTATINA", "COMPRIMIDO 20 mg", "C10AA07", "Dislipidemias / prevención cardiovascular"),
  c("SALBUTAMOL", "SOLUCIÓN PARA NEBULIZAR 5 mg/ml", "R03AC02", "Asma / EPOC / broncoespasmo"),
  c("SALBUTAMOL", "AEROSOL BRONQUIAL 100 mcg / dosis", "R03AC02", "Asma / EPOC / broncoespasmo"),
  c("SALES DE REHIDRATACION ORAL (SRO)", "POLVO Composición en sales registradas en ANMAT como SRO", "A07CA", "Deshidratación por diarrea aguda"),
  c("SIMVASTATINA", "COMPRIMIDO 20 mg", "C10AA01", "Dislipidemias / prevención cardiovascular"),
  c("SULFAMETOXAZOL+TRIMETOPRIMA -cotrimoxazol-", "COMPRIMIDO RANURADO 800 mg SMX+160 mg TMP", "J01EE01", "Infecciones bacterianas"),
  c("SULFAMETOXAZOL+TRIMETOPRIMA -cotrimoxazol-", "SUSPENSIÓN ORAL 200 mg SMX + 40 mg TMP/ 5 ml", "J01EE01", "Infecciones bacterianas"),
  c("TOBRAMICINA", "SOLUCIÓN OFTÁLMICA 0.30%", "S01AA12", "Infecciones oculares (conjuntivitis bacteriana)"),
  c("VALPROATO DE MAGNESIO", "COMPRIMIDO 400 mg", "N03AG01", "Epilepsia / trastorno bipolar"),
  c("VITAMINA D", "SOLUCIÓN ORAL 300 a 500 UI/gota", "A11CC", "Déficit de vitamina D")
)

df_2021 <- do.call(rbind, lapply(items_2021, function(x) {
  data.frame(
    principio_activo = x[1],
    presentacion = x[2],
    grupo_ATC = etiqueta_grupo_atc(x[3]),
    codigo_ATC = x[3],
    problema_de_salud = x[4],
    fuente = fuente_2021,
    stringsAsFactors = FALSE
  )
}))

items_2026 <- list(
  c("Aspirina", "No especificada en Anexo (solo DCI)", "B01AC06", "Prevención cardiovascular (antiagregante)"),
  c("Atorvastatina", "No especificada en Anexo (solo DCI)", "C10AA05", "Dislipidemias / prevención cardiovascular"),
  c("Candesartán", "No especificada en Anexo (solo DCI)", "C09CA06", "Hipertensión arterial / insuficiencia cardíaca"),
  c("Hidroclorotiazida", "No especificada en Anexo (solo DCI)", "C03AA03", "Hipertensión arterial"),
  c("Ramipril", "No especificada en Anexo (solo DCI)", "C09AA05", "Hipertensión arterial / insuficiencia cardíaca / prevención cardiovascular"),
  c("Rosuvastatina", "No especificada en Anexo (solo DCI)", "C10AA07", "Dislipidemias / prevención cardiovascular")
)

df_2026 <- do.call(rbind, lapply(items_2026, function(x) {
  data.frame(
    principio_activo = x[1],
    presentacion = x[2],
    grupo_ATC = etiqueta_grupo_atc(x[3]),
    codigo_ATC = x[3],
    problema_de_salud = x[4],
    fuente = fuente_2026,
    stringsAsFactors = FALSE
  )
}))

stopifnot(
  nrow(df_2021) == 128L,
  nrow(df_2026) == 6L,
  !any(is.na(df_2021$grupo_ATC)),
  !any(is.na(df_2026$grupo_ATC)),
  identical(names(df_2021), c("principio_activo", "presentacion", "grupo_ATC", "codigo_ATC", "problema_de_salud", "fuente")),
  identical(names(df_2026), c("principio_activo", "presentacion", "grupo_ATC", "codigo_ATC", "problema_de_salud", "fuente"))
)

write.csv(df_2021, "data/manual/listado_2021.csv", row.names = FALSE, fileEncoding = "UTF-8")
write.csv(df_2026, "data/manual/listado_2026.csv", row.names = FALSE, fileEncoding = "UTF-8")

t21 <- as.data.frame(table(grupo_ATC = df_2021$grupo_ATC), stringsAsFactors = FALSE)
t21 <- t21[order(-t21$Freq), ]
print(t21, row.names = FALSE)
cat("Total presentaciones 2021:", nrow(df_2021),
    "| Códigos ATC únicos:", length(unique(df_2021$codigo_ATC)),
    "| Nombres únicos:", length(unique(df_2021$principio_activo)), "\n")
cat("Total 2026:", nrow(df_2026),
    "| Códigos ATC en común:", paste(intersect(df_2021$codigo_ATC, df_2026$codigo_ATC), collapse = ", "), "\n")

message("Generados data/manual/listado_2021.csv (128 ítems) y data/manual/listado_2026.csv (6 ítems).")
