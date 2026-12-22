"""Extractor determinístico de texto, tablas y metadatos para Boletines Epidemiológicos Nacionales (BEN).

Tecnología exclusivamente determinística (sin IA / LLM):
- PyMuPDF para lectura rápida por página, detección de texto extraíble y OCR fallback.
- pdfplumber para tablas estructuradas (ej. Tabla de Eventos de Notificación Obligatoria).
- Tesseract OCR opcional (cuando el PDF es escaneado y pytesseract/tesseract están instalados).
- Expresiones regulares, diccionarios controlados y reglas explícitas por sección.
"""

from __future__ import annotations

import logging
import re
import shutil
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

import pdfplumber
import pymupdf

from python.ben_common import clean_whitespace, utc_now_iso
from python.ben_dictionaries import (
    detect_events,
    detect_jurisdictions,
    parse_ar_number,
)

LOGGER = logging.getLogger("ben_extractor")

RE_TOC_LINE = re.compile(
    r"^(?:([IVX]+(?:\.\d+(?:\.[A-Z])?)?)\.\s+)?(.+?)\.{2,}\s*(\d{1,3})\s*$"
)
RE_SECTION_HEADING = re.compile(
    r"^([IVX]+(?:\.\d+(?:\.[A-Z])?)?)\.\s+([^\n]{3,140})$",
    re.MULTILINE,
)

RE_COVER_BEN = re.compile(r"(?:N[°º]\s*|BEN\s*N?[°º]?\s*)(\d{2,4})", re.IGNORECASE)
RE_COVER_SE = re.compile(r"Semana\s+epidemiol[oó]gica\s+(\d{1,2})", re.IGNORECASE)
RE_COVER_ANIO = re.compile(r"A[ÑN]O\s+(20\d{2})", re.IGNORECASE)
RE_COVER_PERIODO = re.compile(
    r"(Desde\s+\d{1,2}/\d{1,2}(?:/\d{2,4})?\s+al\s+\d{1,2}/\d{1,2}(?:/\d{2,4})?)",
    re.IGNORECASE,
)
RE_FECHA_PUB = re.compile(
    r"Fecha\s+de\s+publicaci[oó]n\s*[:\n\r ]*\s*(\d{1,2}/\d{1,2}/20\d{2})",
    re.IGNORECASE,
)

# Patrones cuantitativos controlados (separa estrictamente sospechosos / notificados / confirmados / fallecidos / tasas)
QUANT_RULES: List[Dict[str, Any]] = [
    {
        "regla": "regex_casos_sospechosos",
        "indicador": "Casos sospechosos",
        "unidad": "casos",
        "es_tasa": False,
        "patron": re.compile(
            r"(?<!\d)(\d[\d.,]*)\s+casos\s+sospechosos(?:\s+de\s+([a-záéíóúñ\s-]{3,45}))?",
            re.IGNORECASE,
        ),
    },
    {
        "regla": "regex_casos_confirmados",
        "indicador": "Casos confirmados",
        "unidad": "casos",
        "es_tasa": False,
        "patron": re.compile(
            r"(?<!\d)(\d[\d.,]*)\s+(?:casos?\s+)?confirmados(?:\s+por\s+laboratorio)?(?:\s+de\s+([a-záéíóúñ\s-]{3,45}))?",
            re.IGNORECASE,
        ),
    },
    {
        "regla": "regex_casos_notificados",
        "indicador": "Casos notificados",
        "unidad": "casos",
        "es_tasa": False,
        "patron": re.compile(
            r"(?<!\d)(\d[\d.,]*)\s+casos\s+notificados(?:\s+de\s+([a-záéíóúñ\s-]{3,45}))?",
            re.IGNORECASE,
        ),
    },
    {
        "regla": "regex_defunciones_fallecidos",
        "indicador": "Defunciones / personas fallecidas",
        "unidad": "defunciones",
        "es_tasa": False,
        "patron": re.compile(
            r"(?<!\d)(\d[\d.,]*)\s+(?:fallecimientos|fallecidos|muertes|defunciones)(?:\s+(?:por|asociad[oa]s\s+a)\s+([a-záéíóúñ\s-]{3,45}))?",
            re.IGNORECASE,
        ),
    },
    {
        "regla": "regex_tasa_100k",
        "indicador": "Tasa / incidencia acumulada por 100.000 hab.",
        "unidad": "por 100.000 hab.",
        "es_tasa": True,
        "patron": re.compile(
            r"(?:tasa|incidencia(?:\s+acumulada)?)\s+(?:de\s+)?(\d+(?:[.,]\d+)?)\s+(?:casos\s+)?(?:por|cada)\s+100[.\s]?000\s+hab",
            re.IGNORECASE,
        ),
    },
]


def _tesseract_available() -> bool:
    return shutil.which("tesseract") is not None


def _ocr_page_pymupdf(page: pymupdf.Page) -> str:
    """Ejecuta OCR determinístico con Tesseract si está instalado."""
    if not _tesseract_available():
        return ""
    try:
        import pytesseract
        from PIL import Image
        import io

        pix = page.get_pixmap(dpi=250)
        img = Image.open(io.BytesIO(pix.tobytes("png")))
        return pytesseract.image_to_string(img, lang="spa+eng") or ""
    except Exception as exc:  # pragma: no cover
        LOGGER.warning("Fallo OCR en página %s: %s", page.number + 1, exc)
        return ""


def _parse_cover_metadata(pages_text: List[str], fallback_meta: Dict[str, Any]) -> Dict[str, Any]:
    """Extrae fecha de publicación, semana, año y período de referencia desde portada y encabezado."""
    p1 = pages_text[0] if pages_text else ""
    header_sample = "\n".join(pages_text[:3])

    # En portada del BEN suele repetirse el encabezado institucional superior "Boletín Epidemiológico Nacional N°XXX, SE YY, Año ZZZZ"
    m_hdr = re.search(
        r"Bolet[íi]n\s+Epidemiol[oó]gico\s+Nacional\s+N[°º]\s*(\d{2,4})\s*,\s*SE\s*(\d{1,2})\s*,\s*A[ñn]o\s*(20\d{2})",
        header_sample,
        re.IGNORECASE,
    )
    num_ben = fallback_meta.get("numero_ben")
    se = fallback_meta.get("semana_epidemiologica")
    anio = fallback_meta.get("anio")
    if m_hdr:
        num_ben = num_ben or int(m_hdr.group(1))
        se = se or int(m_hdr.group(2))
        anio = anio or int(m_hdr.group(3))

    # Portada: tomar la última coincidencia de Fecha de publicación / Desde..al si hay caja histórica superpuesta
    fechas = RE_FECHA_PUB.findall(p1)
    fecha_pub = fechas[-1] if fechas else None
    periodos = RE_COVER_PERIODO.findall(p1)
    periodo_ref = clean_whitespace(periodos[-1]) if periodos else fallback_meta.get("periodo_titulo")

    return {
        "numero_ben_pdf": num_ben,
        "semana_epidemiologica_pdf": se,
        "anio_pdf": anio,
        "fecha_publicacion_texto": fecha_pub,
        "periodo_referencia": periodo_ref,
    }


FOREIGN_COUNTRY_RE = re.compile(
    r"\b(?:Brasil|Paraguay|Per[uú]|Bolivia|Ecuador|Colombia|Venezuela|M[eé]xico|Chile|Uruguay|Estados Unidos|Canad[aá]|Panam[aá]|Costa Rica|Honduras|Guatemala|Nicaragua)\b\s*:?",
    re.IGNORECASE,
)
REGIONAL_MENTION_RE = re.compile(
    r"\b(?:regi[oó]n\s+de\s+las\s+am[eé]ricas|pa[íi]ses\s+end[eé]micos|subregi[oó]n|rep[uú]blica\s+democr[aá]tica\s+del\s+congo|situaci[oó]n\s+mundial|estos\s+pa[íi]ses\s+suman|a\s+nivel\s+regional)\b",
    re.IGNORECASE,
)


def _extract_toc_sections(pages_text: List[str]) -> List[Dict[str, Any]]:
    """Extrae índice de secciones desde `Contenido` (una o varias líneas) y encabezados romanos."""
    sections: List[Dict[str, Any]] = []
    seen = set()
    toc_pages = set()

    for idx in range(min(8, len(pages_text))):
        txt = pages_text[idx]
        if "contenido" not in txt.lower():
            continue
        toc_pages.add(idx + 1)
        lines = [clean_whitespace(ln) for ln in txt.splitlines() if clean_whitespace(ln)]
        i = 0
        while i < len(lines):
            ln = lines[i]
            m = RE_TOC_LINE.match(ln)
            if m:
                code = m.group(1) or ""
                title = clean_whitespace(m.group(2))
                page_num = int(m.group(3))
                key = (code, title, page_num)
                if key not in seen and len(title) >= 3:
                    seen.add(key)
                    sections.append(
                        {
                            "codigo_seccion": code or None,
                            "titulo": title,
                            "pagina_inicio": page_num,
                            "ambito_geografico": _classify_section_scope(title),
                        }
                    )
                i += 1
                continue

            # Formato multi-línea típico de PyMuPDF en BEN 2026: "IV.1." / "Situación regional..." / "24"
            if re.match(r"^[IVX]+(?:\.\d+(?:\.[A-Z])?)?\.$", ln) and i + 2 < len(lines) and lines[i + 2].isdigit():
                code = ln.rstrip(".")
                title = lines[i + 1]
                page_num = int(lines[i + 2])
                key = (code, title, page_num)
                if key not in seen and len(title) >= 3:
                    seen.add(key)
                    sections.append(
                        {
                            "codigo_seccion": code,
                            "titulo": title,
                            "pagina_inicio": page_num,
                            "ambito_geografico": _classify_section_scope(title),
                        }
                    )
                i += 3
                continue

            # Variante "IV. Vigilancia..." en una línea + número de página en la siguiente
            m_inline_code = re.match(r"^([IVX]+(?:\.\d+(?:\.[A-Z])?)?)\.\s+(.+)$", ln)
            if m_inline_code and i + 1 < len(lines) and lines[i + 1].isdigit():
                code = m_inline_code.group(1)
                title = m_inline_code.group(2)
                page_num = int(lines[i + 1])
                key = (code, title, page_num)
                if key not in seen:
                    seen.add(key)
                    sections.append(
                        {
                            "codigo_seccion": code,
                            "titulo": title,
                            "pagina_inicio": page_num,
                            "ambito_geografico": _classify_section_scope(title),
                        }
                    )
                i += 2
                continue

            i += 1

    # Incorporar encabezados del cuerpo evitando páginas de Contenido
    for page_idx, txt in enumerate(pages_text, start=1):
        if page_idx in toc_pages:
            continue
        for m in RE_SECTION_HEADING.finditer(txt):
            code = m.group(1)
            title = clean_whitespace(m.group(2))
            if any(s["pagina_inicio"] == page_idx and s.get("codigo_seccion") == code for s in sections):
                continue
            key = (code, title, page_idx)
            if key not in seen:
                seen.add(key)
                sections.append(
                    {
                        "codigo_seccion": code,
                        "titulo": title,
                        "pagina_inicio": page_idx,
                        "ambito_geografico": _classify_section_scope(title),
                    }
                )

    sections.sort(key=lambda s: (s["pagina_inicio"], s.get("codigo_seccion") or ""))
    return sections


def _classify_section_scope(section_title: str) -> str:
    low = (section_title or "").lower()
    if any(
        tok in low
        for tok in (
            "situación regional",
            "epidemiológica regional",
            "situación mundial",
            "alertas y comunicaciones internacionales",
            "alertas internacionales",
            "región de las américas",
            "subregión",
            "república democrática",
            "países",
        )
    ):
        return "Regional / Internacional"
    return "Nacional / Jurisdiccional"


def _section_for_page(page_num: int, sections: List[Dict[str, Any]]) -> Dict[str, Any]:
    """Asocia una página al capítulo activo del índice determinístico."""
    current = {
        "codigo_seccion": None,
        "titulo": "Cuerpo general del boletín",
        "pagina_inicio": 1,
        "ambito_geografico": "Nacional / Jurisdiccional",
    }
    for sec in sections:
        if sec["pagina_inicio"] <= page_num:
            current = sec
        else:
            break
    return current


def _extract_eno_tables(
    pdf_path: Path,
    bulletin_meta: Dict[str, Any],
    periodo_ref: Optional[str],
    now: str,
) -> List[Dict[str, Any]]:
    """Extrae filas estructuradas de la 'Tabla de Eventos de Notificación Obligatoria (ENO) seleccionados'."""
    records: List[Dict[str, Any]] = []
    boletin_id = bulletin_meta["boletin_id"]

    with pdfplumber.open(pdf_path) as pdf:
        # La tabla ENO priorizados suele ubicarse entre las páginas 7 y 16
        max_scan = min(20, len(pdf.pages))
        for page_idx in range(max_scan):
            page = pdf.pages[page_idx]
            page_num = page_idx + 1
            page_text = page.extract_text() or ""
            if "eventos de notificación obligatoria" not in page_text.lower() and "mediana" not in page_text.lower():
                continue

            # Buscar el período explícito en el epígrafe de la tabla (ej. SE 1 a 47 de 2026)
            m_epig = re.search(r"(SE\s*1\s*(?:a|al|-)\s*\d{1,2}\s*(?:de|/)\s*20\d{2})", page_text, re.IGNORECASE)
            periodo_tabla = clean_whitespace(m_epig.group(1)) if m_epig else periodo_ref

            tables = page.extract_tables() or []
            for t in tables:
                if not t or len(t) < 2:
                    continue
                header_row = [clean_whitespace(c or "") for c in t[0]]
                header_joined = " | ".join(header_row).lower()
                if "evento" not in header_joined or "mediana" not in header_joined:
                    continue

                # Ubicar índices de columnas dinámicamente por encabezado real
                idx_grupo = next((i for i, h in enumerate(header_row) if "grupo" in h.lower()), 0)
                idx_evento = next((i for i, h in enumerate(header_row) if "evento" in h.lower()), 1)
                idx_med = next((i for i, h in enumerate(header_row) if "mediana" in h.lower()), 2)
                idx_acum = next((i for i, h in enumerate(header_row) if "acumulado" in h.lower() and i != idx_med), 3)
                idx_sit_anio = next((i for i, h in enumerate(header_row) if "va del año" in h.lower()), None)
                idx_sit_4s = next((i for i, h in enumerate(header_row) if "4 semanas" in h.lower()), None)

                col_acum_label = header_row[idx_acum] if idx_acum < len(header_row) else "Acumulado anual"
                grupo_actual = ""

                for row in t[1:]:
                    cells = [clean_whitespace(c or "") for c in row]
                    if not any(cells):
                        continue
                    # Saltar encabezados repetidos al partir de página
                    if idx_evento < len(cells) and cells[idx_evento].lower() == "evento":
                        continue
                    if idx_grupo < len(cells) and cells[idx_grupo]:
                        grupo_actual = cells[idx_grupo]
                    evento_nombre = cells[idx_evento] if idx_evento < len(cells) else ""
                    if not evento_nombre or evento_nombre.lower().startswith("nota"):
                        continue

                    med_txt = cells[idx_med] if idx_med < len(cells) else ""
                    acum_txt = cells[idx_acum] if idx_acum < len(cells) else ""
                    sit_anio = cells[idx_sit_anio] if idx_sit_anio is not None and idx_sit_anio < len(cells) else ""
                    sit_4s = cells[idx_sit_4s] if idx_sit_4s is not None and idx_sit_4s < len(cells) else ""

                    val_acum, amb_acum = parse_ar_number(acum_txt, es_tasa=False)
                    if val_acum is not None:
                        records.append(
                            {
                                "boletin_id": boletin_id,
                                "numero_ben": bulletin_meta.get("numero_ben"),
                                "anio": bulletin_meta.get("anio"),
                                "semana_epidemiologica": bulletin_meta.get("semana_epidemiologica"),
                                "fecha_publicacion": bulletin_meta.get("fecha_publicacion_texto"),
                                "evento_sanitario": grupo_actual or "Eventos de Notificación Obligatoria (ENO)",
                                "enfermedad": evento_nombre,
                                "jurisdiccion": "Total País",
                                "ambito_geografico": "Nacional",
                                "indicador": f"Casos notificados acumulados ({col_acum_label})",
                                "valor": int(val_acum) if float(val_acum).is_integer() and not amb_acum else val_acum,
                                "unidad": "casos notificados",
                                "definicion_indicador": (
                                    "Casos acumulados en SNVS 2.0 según Tabla ENO priorizados "
                                    f"(mediana 2022–2025: {med_txt or 's/d'}; situación anual: {sit_anio or 's/d'}; "
                                    f"últimas 4 SE: {sit_4s or 's/d'})."
                                ),
                                "mediana_historica_texto": med_txt,
                                "situacion_anio": sit_anio,
                                "situacion_ultimas_4_semanas": sit_4s,
                                "periodo_referencia": periodo_tabla,
                                "pagina_pdf": page_num,
                                "seccion_origen": "Tabla ENO priorizados (SNVS 2.0)",
                                "texto_origen": f"{grupo_actual} | {evento_nombre} | Mediana={med_txt} | Acumulado={acum_txt} | Año={sit_anio} | 4SE={sit_4s}",
                                "url_documento": bulletin_meta.get("url_pdf"),
                                "fecha_extraccion": now,
                                "metodo_extraccion": "pdfplumber_tabla_eno",
                                "regla_extraccion": "tabla_eno_acumulado_anual",
                                "estado_validacion": "requiere_revision_manual" if amb_acum else "extraido_automaticamente",
                            }
                        )

    return records


def _extract_narrative_findings(
    pages_text: List[str],
    sections: List[Dict[str, Any]],
    bulletin_meta: Dict[str, Any],
    periodo_ref: Optional[str],
    now: str,
) -> Tuple[List[Dict[str, Any]], List[Dict[str, Any]], List[str]]:
    """Extrae menciones de eventos, alertas, recomendaciones e indicadores narrativos trazables."""
    boletin_id = bulletin_meta["boletin_id"]
    event_hits: Dict[Tuple[str, str], Dict[str, Any]] = {}
    narrative_indicators: List[Dict[str, Any]] = []
    recommendations: List[str] = []
    seen_recs = set()

    for page_num, page_text in enumerate(pages_text, start=1):
        sec = _section_for_page(page_num, sections)
        sec_title = sec["titulo"]
        scope = sec["ambito_geografico"]

        # Partir por oraciones simples conservando contexto
        sentences = [clean_whitespace(s) for s in re.split(r"(?<=[.!?])\s+|\n{2,}", page_text) if len(clean_whitespace(s)) >= 20]
        for sent in sentences:
            low = sent.lower()

            # Evitar registrar referencias de índice o pies institucionales
            if "contenido" in low and "..." in sent:
                continue

            matched_events = detect_events(sent)
            matched_juris = detect_jurisdictions(sent)

            for ev in matched_events:
                key = (ev["evento_sanitario"], ev["enfermedad"])
                entry = event_hits.setdefault(
                    key,
                    {
                        "evento_sanitario": ev["evento_sanitario"],
                        "enfermedad": ev["enfermedad"],
                        "paginas": [],
                        "secciones": [],
                        "jurisdicciones": [],
                        "menciones": 0,
                        "tiene_alerta_emergente": False,
                        "fragmento_respaldo": sent[:320],
                    },
                )
                entry["menciones"] += 1
                if page_num not in entry["paginas"]:
                    entry["paginas"].append(page_num)
                if sec_title not in entry["secciones"]:
                    entry["secciones"].append(sec_title)
                if scope == "Nacional / Jurisdiccional":
                    for jur in matched_juris:
                        if jur not in entry["jurisdicciones"]:
                            entry["jurisdicciones"].append(jur)
                if any(w in low for w in ("alerta", "brote", "emergente", "aumento sostenido", "por encima de lo esperado")):
                    entry["tiene_alerta_emergente"] = True

            # Recomendaciones sanitarias explícitas
            if any(w in low for w in ("se recomienda", "recomendaciones para", "notificar de forma inmediata", "fortalecer las coberturas de vacunación")):
                if "recomendaciones" in sec_title.lower() or "recomend" in low:
                    snippet = sent[:280]
                    if snippet not in seen_recs and len(recommendations) < 25:
                        seen_recs.add(snippet)
                        recommendations.append(f"[Pág. {page_num} · {sec_title}] {snippet}")

            # Solo extraer cifras narrativas de secciones nacionales / jurisdiccionales (evitar confundir cifras de otros países o Américas)
            if scope != "Nacional / Jurisdiccional":
                continue
            if FOREIGN_COUNTRY_RE.search(sent) or REGIONAL_MENTION_RE.search(sent):
                # Evitar falsos positivos como "con antecedente de viaje a Brasil" dentro de reportes argentinos
                if "antecedente de viaje" not in low and "en argentina" not in low:
                    continue
            if not matched_events:
                continue

            # Resolver jurisdicción sin inventar: si hay exactamente 1 jurisdicción en la oración, asignarla; si hay 0, "Sin especificar en oración"; si hay >1, "Múltiples / revisión manual"
            if len(matched_juris) == 1:
                jur_asignada = matched_juris[0]
                jur_ambigua = False
            elif len(matched_juris) == 0:
                jur_asignada = "Total País" if ("en argentina" in low or "nivel nacional" in low or "snvs" in low) else "Sin especificar en fragmento"
                jur_ambigua = False
            else:
                jur_asignada = "Múltiples jurisdicciones (" + ", ".join(matched_juris[:4]) + ")"
                jur_ambigua = True

            for rule in QUANT_RULES:
                for m in rule["patron"].finditer(sent):
                    raw_num = m.group(1)
                    val, num_amb = parse_ar_number(raw_num, es_tasa=rule["es_tasa"])
                    if val is None:
                        continue
                    # Seleccionar evento más específico mencionado en el match o en la oración
                    ev_obj = matched_events[0]
                    if m.lastindex and m.lastindex >= 2 and m.group(2):
                        sub_evs = detect_events(m.group(2))
                        if sub_evs:
                            ev_obj = sub_evs[0]

                    requiere_rev = num_amb or jur_ambigua or (jur_asignada == "Sin especificar en fragmento")
                    narrative_indicators.append(
                        {
                            "boletin_id": boletin_id,
                            "numero_ben": bulletin_meta.get("numero_ben"),
                            "anio": bulletin_meta.get("anio"),
                            "semana_epidemiologica": bulletin_meta.get("semana_epidemiologica"),
                            "fecha_publicacion": bulletin_meta.get("fecha_publicacion_texto"),
                            "evento_sanitario": ev_obj["evento_sanitario"],
                            "enfermedad": ev_obj["enfermedad"],
                            "jurisdiccion": jur_asignada,
                            "ambito_geografico": "Nacional / Jurisdiccional",
                            "indicador": rule["indicador"],
                            "valor": int(val) if float(val).is_integer() and not rule["es_tasa"] and not num_amb else val,
                            "unidad": rule["unidad"],
                            "definicion_indicador": f"Mención cuantitativa en cuerpo del boletín ({rule['regla']}).",
                            "periodo_referencia": periodo_ref,
                            "pagina_pdf": page_num,
                            "seccion_origen": sec_title,
                            "texto_origen": sent[:360],
                            "url_documento": bulletin_meta.get("url_pdf"),
                            "fecha_extraccion": now,
                            "metodo_extraccion": "pymupdf_reglas_deterministicas",
                            "regla_extraccion": rule["regla"],
                            "estado_validacion": "requiere_revision_manual" if requiere_rev else "extraido_automaticamente",
                        }
                    )

    events_list = sorted(event_hits.values(), key=lambda x: (-x["menciones"], x["enfermedad"]))
    return events_list, narrative_indicators, recommendations


def extract_bulletin(pdf_path: Path, bulletin_meta: Dict[str, Any]) -> Dict[str, Any]:
    """Ejecuta extracción completa y determinística sobre un PDF del BEN."""
    now = utc_now_iso()
    pages_text: List[str] = []
    ocr_pages: List[int] = []
    error_msg: Optional[str] = None

    try:
        with pymupdf.open(pdf_path) as doc:
            for idx, page in enumerate(doc):
                txt = page.get_text("text") or ""
                if len(clean_whitespace(txt)) < 40:
                    ocr_txt = _ocr_page_pymupdf(page)
                    if ocr_txt:
                        txt = ocr_txt
                        ocr_pages.append(idx + 1)
                pages_text.append(txt)
    except Exception as exc:
        error_msg = str(exc)

    num_pages = len(pages_text)
    total_chars = sum(len(clean_whitespace(t)) for t in pages_text)
    avg_chars = (total_chars / num_pages) if num_pages else 0.0
    requiere_ocr = avg_chars < 60.0 and not ocr_pages

    cover = _parse_cover_metadata(pages_text, bulletin_meta)
    merged_meta = {
        **bulletin_meta,
        "fecha_publicacion_texto": cover["fecha_publicacion_texto"],
        "periodo_referencia": cover["periodo_referencia"],
        "numero_ben": bulletin_meta.get("numero_ben") or cover["numero_ben_pdf"],
        "semana_epidemiologica": bulletin_meta.get("semana_epidemiologica") or cover["semana_epidemiologica_pdf"],
        "anio": bulletin_meta.get("anio") or cover["anio_pdf"],
    }

    sections = _extract_toc_sections(pages_text)

    if error_msg or requiere_ocr:
        return {
            "meta": merged_meta,
            "doc_info": {
                "num_paginas": num_pages,
                "caracteres_totales": total_chars,
                "caracteres_promedio_por_pagina": round(avg_chars, 2),
                "requiere_ocr": requiere_ocr,
                "ocr_aplicado": bool(ocr_pages),
                "paginas_ocr": ocr_pages,
                "periodo_referencia": merged_meta.get("periodo_referencia"),
                "error": error_msg,
            },
            "secciones": sections,
            "eventos": [],
            "indicadores": [],
            "recomendaciones": [],
            "fecha_extraccion": now,
        }

    eno_records = _extract_eno_tables(pdf_path, merged_meta, merged_meta.get("periodo_referencia"), now)
    events_list, narrative_records, recommendations = _extract_narrative_findings(
        pages_text=pages_text,
        sections=sections,
        bulletin_meta=merged_meta,
        periodo_ref=merged_meta.get("periodo_referencia"),
        now=now,
    )

    all_indicators = eno_records + narrative_records

    return {
        "meta": merged_meta,
        "doc_info": {
            "num_paginas": num_pages,
            "caracteres_totales": total_chars,
            "caracteres_promedio_por_pagina": round(avg_chars, 2),
            "requiere_ocr": False,
            "ocr_aplicado": bool(ocr_pages),
            "paginas_ocr": ocr_pages,
            "periodo_referencia": merged_meta.get("periodo_referencia"),
            "error": None,
        },
        "secciones": sections,
        "eventos": events_list,
        "indicadores": all_indicators,
        "recomendaciones": recommendations,
        "fecha_extraccion": now,
    }
