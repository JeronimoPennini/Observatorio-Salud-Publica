"""Pruebas unitarias e integrales determinísticas para el sistema BEN (sin IA)."""

from __future__ import annotations

import json
from pathlib import Path

from python.ben_common import make_boletin_id, normalize_ben_url
from python.ben_dictionaries import detect_events, detect_jurisdictions, parse_ar_number
from python.ben_extractor import extract_bulletin
from python.ben_quality import deduplicate_records, validate_bulletin_quality


def test_normalize_ben_url_handles_blank_prefix() -> None:
    assert (
        normalize_ben_url("blank:#/sites/default/files/2026/01/ben-797-se-7.pdf")
        == "https://www.argentina.gob.ar/sites/default/files/2026/01/ben-797-se-7.pdf"
    )
    assert (
        normalize_ben_url("blank:#https://www.argentina.gob.ar/sites/default/files/ben.pdf")
        == "https://www.argentina.gob.ar/sites/default/files/ben.pdf"
    )


def test_make_boletin_id_is_deterministic() -> None:
    assert make_boletin_id(2026, 838, 48, "ben_838_se_48_vf.pdf") == "BEN-838-SE48-2026"


def test_parse_ar_number_separates_thousands_from_decimals() -> None:
    val, amb = parse_ar_number("12.345", es_tasa=False)
    assert val == 12345.0 and amb is False

    val_dec, amb_dec = parse_ar_number("199,5", es_tasa=True)
    assert val_dec == 199.5 and amb_dec is False

    # Conteo absoluto con decimal ambiguo debe marcar revisión manual
    _, amb_count = parse_ar_number("12.4", es_tasa=False)
    assert amb_count is True


def test_detect_jurisdictions_avoids_caba_pba_collision() -> None:
    found = detect_jurisdictions("Se notificó un caso en la Ciudad Autónoma de Buenos Aires.")
    assert "CABA" in found
    assert "Buenos Aires" not in found

    found_pba = detect_jurisdictions("En la Provincia de Buenos Aires se confirmaron 6 casos.")
    assert "Buenos Aires" in found_pba


def test_detect_events_controlled_dictionary() -> None:
    evs = detect_events("Actualización epidemiológica de Dengue y Sarampión en Argentina.")
    names = {e["enfermedad"] for e in evs}
    assert "Dengue" in names
    assert "Sarampión" in names


def test_deduplicate_and_quality_never_auto_validates() -> None:
    rec = {
        "boletin_id": "BEN-838-SE48-2026",
        "pagina_pdf": 9,
        "seccion_origen": "Tabla ENO",
        "enfermedad": "Dengue",
        "jurisdiccion": "Total País",
        "indicador": "Casos notificados acumulados",
        "valor": 100,
        "unidad": "casos",
        "texto_origen": "Tabla",
        "estado_validacion": "extraido_automaticamente",
    }
    clean, dups = deduplicate_records([rec, dict(rec)])
    assert len(clean) == 1 and dups == 1

    qc = validate_bulletin_quality(
        bulletin_meta={"numero_ben": 838, "semana_epidemiologica": 48},
        doc_info={"num_paginas": 70, "caracteres_promedio_por_pagina": 1200.0, "periodo_referencia": "SE 48"},
        events=[{"enfermedad": "Dengue"}],
        indicators=clean,
    )
    assert qc["estado_validacion"] == "extraido_automaticamente"
    assert qc["estado_validacion"] != "validado"


def test_reproducibility_on_sample_pdf_if_present() -> None:
    sample_pdf = Path("data/boletines/raw/2026/ben_838_se_48_vf.pdf")
    if not sample_pdf.exists():
        sample_pdf = Path("data/raw/ben_test/ben_838_se_48_vf.pdf")
    if not sample_pdf.exists():
        return

    meta = {
        "boletin_id": "BEN-838-SE48-2026",
        "numero_ben": 838,
        "semana_epidemiologica": 48,
        "anio": 2026,
        "url_pdf": "https://www.argentina.gob.ar/sites/default/files/2026/01/ben_838_se_48_vf.pdf",
    }
    r1 = extract_bulletin(sample_pdf, meta)
    r2 = extract_bulletin(sample_pdf, meta)
    assert len(r1["indicadores"]) == len(r2["indicadores"])
    assert json.dumps(r1["secciones"], sort_keys=True) == json.dumps(r2["secciones"], sort_keys=True)
