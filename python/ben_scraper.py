"""Scraper determinístico de Boletines Epidemiológicos Nacionales (BEN).

Fuente oficial:
https://www.argentina.gob.ar/salud/boletin-epidemiologico-nacional

Características:
- Sin modelos de IA ni dependencias pagas.
- Detecta páginas anuales y enlaces PDF (incluyendo quirk CMS `blank:#`).
- Verifica integridad de descarga (%PDF + SHA-256).
- Conserva historiales si un PDF publicado previamente cambia su hash.
"""

from __future__ import annotations

import logging
import re
from pathlib import Path
from typing import Any, Dict, List, Optional
from urllib.parse import urlparse

import requests
from bs4 import BeautifulSoup

from python.ben_common import (
    BASE_HOST,
    BEN_HOME_URL,
    clean_whitespace,
    make_boletin_id,
    normalize_ben_url,
    sha256_bytes,
    utc_now_iso,
)

LOGGER = logging.getLogger("ben_scraper")

USER_AGENT = "ObservatorioSaludPublicaArgentina/1.0 (+https://jeronimopennini.github.io/Observatorio-Salud-Publica/)"

HEADER_RE = re.compile(
    r"BEN\s*(?:N[°º.]*\s*)?(\d{2,4}).*?(?:SE|S\.?E\.?)\s*(\d{1,2})(?:\s*\(([^)]+)\))?",
    re.IGNORECASE,
)
FILENAME_RE = re.compile(
    r"ben[_-](\d{2,4})(?:[_-]se[_-](\d{1,2}))?",
    re.IGNORECASE,
)


def create_session() -> requests.Session:
    session = requests.Session()
    session.headers.update({"User-Agent": USER_AGENT, "Accept-Language": "es-AR,es;q=0.9"})
    return session


def discover_year_pages(session: requests.Session, timeout: int = 30) -> Dict[int, str]:
    """Consulta la portada oficial del BEN y obtiene las URLs por año."""
    resp = session.get(BEN_HOME_URL, timeout=timeout)
    resp.raise_for_status()
    soup = BeautifulSoup(resp.text, "lxml")

    year_pages: Dict[int, str] = {}
    for a in soup.find_all("a", href=True):
        href = a["href"].strip()
        m = re.search(r"/boletin(?:es)?[-_/](20\d{2})\b", href, re.IGNORECASE)
        if not m:
            m = re.search(r"boletines-(20\d{2})\b", href, re.IGNORECASE)
        if m:
            anio = int(m.group(1))
            full_url = normalize_ben_url(href, BASE_HOST)
            if "boletin-epidemiologico-nacional" in full_url:
                year_pages[anio] = full_url

    return dict(sorted(year_pages.items(), reverse=True))


def _parse_edition_metadata(heading_text: str, link_text: str, pdf_url: str, page_year: int) -> Dict[str, Any]:
    h_clean = clean_whitespace(heading_text)
    l_clean = clean_whitespace(link_text)
    filename = Path(urlparse(pdf_url).path).name

    numero_ben: Optional[int] = None
    semana: Optional[int] = None
    periodo_titulo: Optional[str] = None
    fuente_claves = "sin_clave"

    m = HEADER_RE.search(h_clean) or HEADER_RE.search(l_clean)
    if m:
        numero_ben = int(m.group(1))
        semana = int(m.group(2))
        periodo_titulo = clean_whitespace(m.group(3)) if m.group(3) else None
        fuente_claves = "encabezado_html"
    else:
        mf = FILENAME_RE.search(filename)
        if mf:
            numero_ben = int(mf.group(1))
            semana = int(mf.group(2)) if mf.group(2) else None
            fuente_claves = "nombre_archivo_pdf"
        else:
            m_num = re.search(r"BEN\s*(?:N[°º.]*\s*)?(\d{2,4})", f"{h_clean} {l_clean}", re.IGNORECASE)
            if m_num:
                numero_ben = int(m_num.group(1))
                fuente_claves = "encabezado_parcial"

    anio_detectado = page_year
    if periodo_titulo:
        m_y = re.search(r"\b(20\d{2})\b", periodo_titulo)
        if m_y:
            anio_detectado = int(m_y.group(1))

    boletin_id = make_boletin_id(anio_detectado, numero_ben, semana, filename)
    return {
        "boletin_id": boletin_id,
        "numero_ben": numero_ben,
        "semana_epidemiologica": semana,
        "anio": anio_detectado,
        "anio_pagina_archivo": page_year,
        "periodo_titulo": periodo_titulo,
        "encabezado_html": h_clean or l_clean,
        "nombre_archivo": filename,
        "url_pdf": pdf_url,
        "fuente_claves": fuente_claves,
    }


def parse_year_page(session: requests.Session, page_year: int, page_url: str, timeout: int = 30) -> List[Dict[str, Any]]:
    """Extrae el catálogo de boletines publicados en una página anual del MSAL."""
    resp = session.get(page_url, timeout=timeout)
    resp.raise_for_status()
    soup = BeautifulSoup(resp.text, "lxml")

    results: List[Dict[str, Any]] = []
    seen_urls = set()

    # 1. Barrido estructurado por bloques <h4> -> <h5>/<ul> -> <p><a href="*.pdf">
    for h4 in soup.find_all(["h3", "h4"]):
        h_text = clean_whitespace(h4.get_text(" ", strip=True))
        if not re.search(r"\bBEN\b|bolet[íi]n", h_text, re.IGNORECASE):
            continue

        temas_html: List[str] = []
        pdf_link_tag = None

        sib = h4.find_next_sibling()
        steps = 0
        while sib is not None and steps < 12:
            steps += 1
            if sib.name in ("h3", "h4", "hr"):
                break
            if sib.name == "ul":
                temas_html.extend(
                    clean_whitespace(li.get_text(" ", strip=True))
                    for li in sib.find_all("li")
                    if clean_whitespace(li.get_text(" ", strip=True))
                )
            for a in sib.find_all("a", href=True):
                href_norm = normalize_ben_url(a["href"], BASE_HOST)
                if ".pdf" in href_norm.lower():
                    pdf_link_tag = (a, href_norm)
                    break
            if pdf_link_tag is not None:
                break
            sib = sib.find_next_sibling()

        if pdf_link_tag is not None:
            a_tag, pdf_url = pdf_link_tag
            if pdf_url not in seen_urls:
                seen_urls.add(pdf_url)
                meta = _parse_edition_metadata(
                    heading_text=h_text,
                    link_text=a_tag.get_text(" ", strip=True),
                    pdf_url=pdf_url,
                    page_year=page_year,
                )
                meta["temas_portal"] = temas_html
                meta["url_pagina_fuente"] = page_url
                results.append(meta)

    # 2. Respaldo determinístico para enlaces PDF sueltos no capturados por <h4>
    for a in soup.find_all("a", href=True):
        href_norm = normalize_ben_url(a["href"], BASE_HOST)
        if ".pdf" not in href_norm.lower():
            continue
        if href_norm in seen_urls:
            continue
        if "ben" not in href_norm.lower() and "boletin" not in a.get_text(" ", strip=True).lower():
            continue
        seen_urls.add(href_norm)
        prev_h = a.find_previous(["h3", "h4"])
        h_text = clean_whitespace(prev_h.get_text(" ", strip=True)) if prev_h else ""
        meta = _parse_edition_metadata(
            heading_text=h_text,
            link_text=a.get_text(" ", strip=True),
            pdf_url=href_norm,
            page_year=page_year,
        )
        meta["temas_portal"] = []
        meta["url_pagina_fuente"] = page_url
        results.append(meta)

    # Orden descendente por año, semana epidemiológica y número BEN
    results.sort(
        key=lambda r: (
            r.get("anio") or 0,
            r.get("numero_ben") or 0,
            r.get("semana_epidemiologica") or 0,
        ),
        reverse=True,
    )
    return results


def download_pdf_if_needed(
    session: requests.Session,
    entry: Dict[str, Any],
    raw_dir: Path,
    existing_index: Dict[str, Dict[str, Any]],
    timeout: int = 60,
) -> Dict[str, Any]:
    """Descarga un PDF si es nuevo o cambió en origen; preserva revisiones históricas."""
    boletin_id = entry["boletin_id"]
    year_folder = raw_dir / str(entry.get("anio_pagina_archivo") or entry.get("anio") or "sin_anio")
    year_folder.mkdir(parents=True, exist_ok=True)
    target_path = year_folder / entry["nombre_archivo"]

    prev = existing_index.get(boletin_id)
    now = utc_now_iso()

    # Si ya existe localmente con hash registrado, verificar si requiere consulta remota o descarga
    resp = session.get(entry["url_pdf"], timeout=timeout)
    resp.raise_for_status()
    content = resp.content

    if not content.startswith(b"%PDF"):
        raise ValueError(f"El recurso descargado no tiene cabecera %PDF válida: {entry['url_pdf']}")

    new_hash = sha256_bytes(content)
    size_bytes = len(content)

    estado_archivo = "nuevo"
    revisiones_previas = list((prev or {}).get("revisiones_historicas", []))

    if target_path.exists():
        old_hash = sha256_bytes(target_path.read_bytes())
        if old_hash == new_hash:
            estado_archivo = "sin_cambios"
        else:
            # No reemplazar silenciosamente el documento anterior: archivarlo con su hash corto
            hist_dir = year_folder / "historico"
            hist_dir.mkdir(parents=True, exist_ok=True)
            hist_name = f"{target_path.stem}_rev_{old_hash[:8]}{target_path.suffix}"
            hist_path = hist_dir / hist_name
            if not hist_path.exists():
                hist_path.write_bytes(target_path.read_bytes())
            revisiones_previas.append(
                {
                    "sha256": old_hash,
                    "archivo_historico": hist_path.as_posix(),
                    "archivado_en": now,
                }
            )
            target_path.write_bytes(content)
            estado_archivo = "modificado_actualizado"
    else:
        target_path.write_bytes(content)
        estado_archivo = "nuevo"

    return {
        **entry,
        "archivo_local": target_path.as_posix(),
        "sha256": new_hash,
        "tamano_bytes": size_bytes,
        "estado_descarga": estado_archivo,
        "detectado_en": (prev or {}).get("detectado_en", now),
        "ultima_verificacion": now,
        "revisiones_historicas": revisiones_previas,
    }
