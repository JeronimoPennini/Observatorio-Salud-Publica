"""Orquestador del sistema determinístico de Boletines Epidemiológicos Nacionales (BEN).

Flujo:
1. Consulta la página oficial de BEN y las páginas anuales configuradas.
2. Detecta boletines nuevos o modificados mediante SHA-256.
3. Conserva PDFs originales en `data/boletines/raw/<anio>/`.
4. Extrae texto, secciones, Tabla ENO, eventos y cifras mediante reglas determinísticas (SIN IA).
5. Aplica controles de calidad (`ben_quality.py`).
6. Genera JSON normalizados:
   - `data/boletines/index.json`
   - `data/boletines/events.json`
   - `data/boletines/indicators.json`
   - `data/boletines/extracted/<boletin_id>.json`
   - `data/boletines/processed/resumen_boletines.json`
   - `data/boletines/runs.json`
"""

from __future__ import annotations

import argparse
import logging
from pathlib import Path
from typing import Any, Dict, List

from python.ben_common import read_json_if_exists, utc_now_iso, write_json_atomic
from python.ben_extractor import extract_bulletin
from python.ben_quality import validate_bulletin_quality
from python.ben_scraper import create_session, discover_year_pages, download_pdf_if_needed, parse_year_page

logging.basicConfig(level=logging.INFO, format="[%(levelname)s] %(message)s")
LOGGER = logging.getLogger("run_ben_pipeline")

DEFAULT_BASE_DIR = Path("data/boletines")


def run_pipeline(
    base_dir: Path = DEFAULT_BASE_DIR,
    years: List[int] | None = None,
    max_per_year: int | None = None,
    force_reextract: bool = False,
    local_only: bool = False,
) -> Dict[str, Any]:
    raw_dir = base_dir / "raw"
    extracted_dir = base_dir / "extracted"
    processed_dir = base_dir / "processed"
    raw_dir.mkdir(parents=True, exist_ok=True)
    extracted_dir.mkdir(parents=True, exist_ok=True)
    processed_dir.mkdir(parents=True, exist_ok=True)

    index_path = base_dir / "index.json"
    events_path = base_dir / "events.json"
    indicators_path = base_dir / "indicators.json"
    runs_path = base_dir / "runs.json"

    prev_index_doc = read_json_if_exists(index_path, {"boletines": []})
    existing_by_id: Dict[str, Dict[str, Any]] = {
        b["boletin_id"]: b for b in prev_index_doc.get("boletines", []) if "boletin_id" in b
    }

    session = create_session()
    discovered_entries: List[Dict[str, Any]] = []
    scan_errors: List[Dict[str, Any]] = []

    if not local_only:
        try:
            year_pages = discover_year_pages(session)
            if years:
                year_pages = {y: u for y, u in year_pages.items() if y in years}
            for y, page_url in sorted(year_pages.items(), reverse=True):
                try:
                    entries = parse_year_page(session, y, page_url)
                    if max_per_year is not None:
                        entries = entries[:max_per_year]
                    discovered_entries.extend(entries)
                except Exception as exc:
                    LOGGER.error("Error leyendo página anual %s (%s): %s", y, page_url, exc)
                    scan_errors.append({"anio": y, "url": page_url, "error": str(exc)})
        except Exception as exc:
            LOGGER.error("Error consultando portada oficial BEN: %s", exc)
            scan_errors.append({"url": "home", "error": str(exc)})

    nuevos = 0
    modificados = 0
    sin_cambios = 0
    errores_descarga = 0

    updated_index: Dict[str, Dict[str, Any]] = dict(existing_by_id)

    for entry in discovered_entries:
        bid = entry["boletin_id"]
        prev = existing_by_id.get(bid)
        extracted_file = extracted_dir / f"{bid}.json"

        try:
            # Verificar si ya existe localmente para evitar re-descarga innecesaria cuando está completo,
            # pero consultar igualmente en origen para detectar cambios de hash en el PDF oficial.
            dl_info = download_pdf_if_needed(session, entry, raw_dir, existing_by_id)
        except Exception as exc:
            LOGGER.error("Error descargando %s (%s): %s", bid, entry.get("url_pdf"), exc)
            errores_descarga += 1
            if prev:
                prev["ultimo_error_descarga"] = str(exc)
                updated_index[bid] = prev
            continue

        estado_dl = dl_info["estado_descarga"]
        needs_extract = (
            force_reextract
            or prev is None
            or estado_dl in ("nuevo", "modificado_actualizado")
            or not extracted_file.exists()
        )

        if estado_dl == "nuevo":
            nuevos += 1
        elif estado_dl == "modificado_actualizado":
            modificados += 1
        else:
            sin_cambios += 1

        if needs_extract:
            LOGGER.info("Extrayendo determinísticamente %s (%s)...", bid, dl_info["archivo_local"])
            raw_extract = extract_bulletin(Path(dl_info["archivo_local"]), dl_info)
            qc = validate_bulletin_quality(
                bulletin_meta=raw_extract["meta"],
                doc_info=raw_extract["doc_info"],
                events=raw_extract["eventos"],
                indicators=raw_extract["indicadores"],
            )

            bulletin_payload = {
                **raw_extract["meta"],
                "sha256": dl_info["sha256"],
                "tamano_bytes": dl_info["tamano_bytes"],
                "archivo_local": dl_info["archivo_local"],
                "doc_info": raw_extract["doc_info"],
                "secciones": raw_extract["secciones"],
                "eventos": raw_extract["eventos"],
                "indicadores": qc["indicadores_limpios"],
                "recomendaciones": raw_extract["recomendaciones"],
                "control_calidad": {
                    "estado_validacion": qc["estado_validacion"],
                    "advertencias": qc["advertencias"],
                    "errores": qc["errores"],
                    "duplicados_removidos": qc["duplicados_removidos"],
                    "total_indicadores": qc["total_indicadores"],
                    "total_indicadores_revision_manual": qc["total_indicadores_revision_manual"],
                    "total_eventos": qc["total_eventos"],
                },
                "fecha_extraccion": raw_extract["fecha_extraccion"],
            }
            write_json_atomic(extracted_file, bulletin_payload)
        else:
            bulletin_payload = read_json_if_exists(extracted_file, {})

        qc_meta = bulletin_payload.get("control_calidad", {})
        updated_index[bid] = {
            "boletin_id": bid,
            "numero_ben": bulletin_payload.get("numero_ben", dl_info.get("numero_ben")),
            "anio": bulletin_payload.get("anio", dl_info.get("anio")),
            "semana_epidemiologica": bulletin_payload.get("semana_epidemiologica", dl_info.get("semana_epidemiologica")),
            "fecha_publicacion": bulletin_payload.get("fecha_publicacion_texto"),
            "periodo_referencia": bulletin_payload.get("periodo_referencia") or dl_info.get("periodo_titulo"),
            "url_pdf": dl_info["url_pdf"],
            "url_pagina_fuente": dl_info.get("url_pagina_fuente"),
            "archivo_local": dl_info["archivo_local"],
            "archivo_extraido": extracted_file.as_posix(),
            "sha256": dl_info["sha256"],
            "tamano_bytes": dl_info["tamano_bytes"],
            "temas_portal": dl_info.get("temas_portal", []),
            "jurisdicciones_mencionadas": sorted(
                {j for ev in bulletin_payload.get("eventos", []) for j in ev.get("jurisdicciones", [])}
            ),
            "total_secciones": len(bulletin_payload.get("secciones", [])),
            "total_eventos": qc_meta.get("total_eventos", 0),
            "total_indicadores": qc_meta.get("total_indicadores", 0),
            "total_indicadores_revision_manual": qc_meta.get("total_indicadores_revision_manual", 0),
            "estado_validacion": qc_meta.get("estado_validacion", "error_extraccion"),
            "advertencias_calidad": qc_meta.get("advertencias", []),
            "detectado_en": dl_info["detectado_en"],
            "ultima_verificacion": dl_info["ultima_verificacion"],
            "fecha_extraccion": bulletin_payload.get("fecha_extraccion"),
            "metodo_extraccion": "deterministico_sin_ia_v1",
            "revisiones_historicas": dl_info.get("revisiones_historicas", []),
        }

    # Reconstruir bases globales determinísticas desde todos los JSON extraídos para garantizar idempotencia
    boletines_ordenados = sorted(
        updated_index.values(),
        key=lambda b: (b.get("anio") or 0, b.get("numero_ben") or 0, b.get("semana_epidemiologica") or 0),
        reverse=True,
    )

    all_events: List[Dict[str, Any]] = []
    all_indicators: List[Dict[str, Any]] = []
    resumen_boletines: List[Dict[str, Any]] = []

    for b in boletines_ordenados:
        ext_path = Path(b["archivo_extraido"])
        if not ext_path.exists():
            continue
        payload = read_json_if_exists(ext_path, {})
        for ev in payload.get("eventos", []):
            all_events.append(
                {
                    "boletin_id": b["boletin_id"],
                    "numero_ben": b.get("numero_ben"),
                    "anio": b.get("anio"),
                    "semana_epidemiologica": b.get("semana_epidemiologica"),
                    "fecha_publicacion": b.get("fecha_publicacion"),
                    "periodo_referencia": b.get("periodo_referencia"),
                    "evento_sanitario": ev.get("evento_sanitario"),
                    "enfermedad": ev.get("enfermedad"),
                    "jurisdicciones": ev.get("jurisdicciones", []),
                    "menciones": ev.get("menciones", 0),
                    "tiene_alerta_emergente": ev.get("tiene_alerta_emergente", False),
                    "paginas_pdf": ev.get("paginas", []),
                    "secciones": ev.get("secciones", []),
                    "fragmento_respaldo": ev.get("fragmento_respaldo"),
                    "url_documento": b.get("url_pdf"),
                    "estado_validacion": b.get("estado_validacion"),
                }
            )
        all_indicators.extend(payload.get("indicadores", []))
        resumen_boletines.append(
            {
                "boletin_id": b["boletin_id"],
                "numero_ben": b.get("numero_ben"),
                "anio": b.get("anio"),
                "semana_epidemiologica": b.get("semana_epidemiologica"),
                "fecha_publicacion": b.get("fecha_publicacion"),
                "periodo_referencia": b.get("periodo_referencia"),
                "secciones": payload.get("secciones", []),
                "recomendaciones": payload.get("recomendaciones", []),
                "control_calidad": payload.get("control_calidad", {}),
            }
        )

    now = utc_now_iso()
    hubo_cambios = (
        nuevos > 0
        or modificados > 0
        or force_reextract
        or not index_path.exists()
        or not events_path.exists()
        or not indicators_path.exists()
    )

    if hubo_cambios:
        write_json_atomic(
            index_path,
            {
                "version_esquema": "1.0.0",
                "actualizado_en": now,
                "metodo": "extraccion_deterministica_sin_ia",
                "total_boletines": len(boletines_ordenados),
                "boletines": boletines_ordenados,
            },
        )
        write_json_atomic(
            events_path,
            {
                "version_esquema": "1.0.0",
                "actualizado_en": now,
                "total_eventos": len(all_events),
                "eventos": all_events,
            },
        )
        write_json_atomic(
            indicators_path,
            {
                "version_esquema": "1.0.0",
                "actualizado_en": now,
                "advertencia_metodologica": (
                    "No comparar valores provenientes de períodos, estrategias de vigilancia o definiciones "
                    "epidemiológicas incompatibles sin verificar la columna periodo_referencia y estado_validacion."
                ),
                "total_indicadores": len(all_indicators),
                "indicadores": all_indicators,
            },
        )
        write_json_atomic(
            processed_dir / "resumen_boletines.json",
            {
                "version_esquema": "1.0.0",
                "actualizado_en": now,
                "boletines": resumen_boletines,
            },
        )

    runs_doc = read_json_if_exists(runs_path, {"ejecuciones": []})
    run_summary = {
        "timestamp_utc": now,
        "years_solicitados": years,
        "max_per_year": max_per_year,
        "detectados_en_portal": len(discovered_entries),
        "nuevos": nuevos,
        "modificados": modificados,
        "sin_cambios": sin_cambios,
        "errores_descarga": errores_descarga,
        "errores_escaneo": scan_errors,
        "total_indexados": len(boletines_ordenados),
        "total_indicadores": len(all_indicators),
        "hubo_cambios_datos": hubo_cambios,
    }
    if hubo_cambios:
        runs_doc["ultima_ejecucion"] = run_summary
        runs_doc["ejecuciones"] = ([run_summary] + runs_doc.get("ejecuciones", []))[:30]
        write_json_atomic(runs_path, runs_doc)
    else:
        LOGGER.info("Sin novedades ni cambios de hash: no se modificaron los archivos JSON versionados.")

    LOGGER.info(
        "Pipeline finalizado: %d boletines indexados (%d nuevos, %d modificados, %d sin cambios), %d indicadores.",
        len(boletines_ordenados),
        nuevos,
        modificados,
        sin_cambios,
        len(all_indicators),
    )
    return run_summary


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Detección, descarga y extracción determinística (sin IA) de Boletines Epidemiológicos Nacionales."
    )
    parser.add_argument(
        "--years",
        type=int,
        nargs="*",
        default=None,
        help="Años específicos a consultar (ej. --years 2026 2025). Si se omite, consulta todos los años enlazados.",
    )
    parser.add_argument(
        "--max-per-year",
        type=int,
        default=None,
        help="Máximo de boletines más recientes por año (útil para pruebas o límite de tamaño en repo).",
    )
    parser.add_argument(
        "--force-reextract",
        action="store_true",
        help="Re-ejecuta la extracción determinística aunque el PDF no haya cambiado de hash.",
    )
    parser.add_argument(
        "--local-only",
        action="store_true",
        help="Reconstruye los JSON globales únicamente desde los PDF/JSON ya descargados sin consultar la web.",
    )
    args = parser.parse_args()
    run_pipeline(
        years=args.years,
        max_per_year=args.max_per_year,
        force_reextract=args.force_reextract,
        local_only=args.local_only,
    )


if __name__ == "__main__":
    main()
