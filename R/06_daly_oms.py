"""Uso: python R/06_daly_oms.py <directorio con los XLSX AAAA.xlsx de la OMS>."""
import csv
import math
import sys
from pathlib import Path

from openpyxl import load_workbook

AGES = ("All ages", "0-4", "5-14", "15-29", "30-49", "50-59", "60-69", "70+")
SEXES = ("Persons", "Females", "Males")

GROUPS = {
    20: "Infecciosas y parasitarias", 380: "Infecciones respiratorias",
    420: "Afecciones maternas", 490: "Afecciones neonatales",
    540: "Deficiencias nutricionales", 610: "Tumores malignos",
    790: "Otros tumores", 800: "Diabetes mellitus",
    810: "Trastornos endocrinos, hematológicos e inmunitarios",
    820: "Trastornos mentales y por consumo de sustancias",
    940: "Afecciones neurológicas", 1020: "Enfermedades de los órganos de los sentidos",
    1100: "Enfermedades cardiovasculares", 1170: "Enfermedades respiratorias",
    1210: "Enfermedades digestivas", 1260: "Enfermedades genitourinarias",
    1330: "Enfermedades de la piel", 1340: "Enfermedades musculoesqueléticas",
    1400: "Anomalías congénitas", 1470: "Afecciones bucales",
    1505: "Síndrome de muerte súbita del lactante",
    1520: "Lesiones no intencionales", 1600: "Lesiones intencionales",
}
CANCERS = {
    620: "Boca y orofaringe", 630: "Esófago", 640: "Estómago",
    650: "Colon y recto", 660: "Hígado", 670: "Páncreas",
    680: "Tráquea, bronquios y pulmón", 690: "Piel y melanoma",
    700: "Mama", 710: "Cuello uterino", 720: "Cuerpo uterino",
    730: "Ovario", 740: "Próstata", 742: "Testículo",
    745: "Riñón", 750: "Vejiga", 751: "Encéfalo y sistema nervioso",
    752: "Vesícula y vías biliares", 753: "Laringe", 754: "Tiroides",
    755: "Mesotelioma", 760: "Linfomas y mieloma múltiple",
    770: "Leucemia", 780: "Otros tumores malignos",
}


def extract(path, year):
    book = load_workbook(path, read_only=True, data_only=True)
    try:
        for age in AGES:
            sheet = book[age]
            sheet.reset_dimensions()
            argentina = None
            populations = {}
            values = {}
            for row in sheet.values:
                if argentina is None:
                    if "ARG" in row:
                        argentina = row.index("ARG")
                    continue
                if row[0] not in SEXES or len(row) <= argentina:
                    continue
                sex, code = row[:2]
                value = row[argentina]
                if str(row[3]).startswith("Population"):
                    populations[sex] = value
                if code in GROUPS or code in CANCERS or code == 0:
                    values[sex, code] = value if isinstance(value, (int, float)) else None

            for sex in SEXES:
                population = populations[sex]
                if not isinstance(population, (int, float)) or population <= 0:
                    raise ValueError(f"Población inválida: {year}, {age}, {sex}")
                for view, labels, total_code in (
                    ("grupos", GROUPS, 0), ("cancer", CANCERS, 610)
                ):
                    total = values[sex, total_code]
                    components = [values[sex, code] for code in labels]
                    subtotal = sum(value for value in components if value is not None)
                    if total is None or not math.isclose(subtotal, total, rel_tol=0.02, abs_tol=0.001):
                        raise ValueError(f"Los subtotales no cierran: {year}, {age}, {sex}, {view}: {subtotal} / {total}")
                    for code, label, value in zip(labels, labels.values(), components):
                        if value is not None:
                            yield (year, age, sex, view, code, label,
                                   round(value * 1000, 4), round(value / population * 100000, 4))
    finally:
        book.close()


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    years = (2000, 2010, 2015, 2019, 2020, 2021, 2022, 2023)
    rows = [row for year in years for row in extract(folder / f"{year}.xlsx", year)]
    output = Path(__file__).resolve().parents[1] / "data/processed/daly_argentina_oms.csv"
    with output.open("w", encoding="utf-8", newline="") as file:
        writer = csv.writer(file, lineterminator="\n")
        writer.writerow(("anio", "edad", "sexo", "vista", "codigo", "causa", "daly", "tasa"))
        writer.writerows(sorted(rows))
