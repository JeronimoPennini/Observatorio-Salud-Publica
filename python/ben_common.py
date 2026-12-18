"""Utilidades comunes para el sistema determinístico de Boletines Epidemiológicos Nacionales (BEN).

Sin modelos de inteligencia artificial ni llamadas a APIs externas de LLM.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
from datetime import datetime, timezone
from pathlib import Path
from typing import Any
from urllib.parse import urljoin

BASE_HOST = "https://www.argentina.gob.ar"
BEN_HOME_URL = f"{BASE_HOST}/salud/boletin-epidemiologico-nacional"

MESES_ES = {
    "enero": 1,
    "febrero": 2,
    "marzo": 3,
    "abril": 4,
    "mayo": 5,
    "junio": 6,
    "julio": 7,
    "agosto": 8,
    "septiembre": 9,
    "setiembre": 9,
    "octubre": 10,
    "noviembre": 11,
    "diciembre": 12,
}


def utc_now_iso() -> str:
    """Devuelve timestamp UTC ISO-8601 sin microsegundos."""
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat()


def normalize_ben_url(href: str, base_url: str = BASE_HOST) -> str:
    """Normaliza enlaces CMS de argentina.gob.ar, incluyendo el prefijo `blank:#`."""
    if not href:
        return ""
    cleaned = href.strip()
    if cleaned.startswith("blank:#"):
        cleaned = cleaned[len("blank:#") :]
    if cleaned.startswith("//"):
        cleaned = "https:" + cleaned
    return urljoin(base_url, cleaned)


def sha256_file(path: Path) -> str:
    """Calcula hash SHA-256 en hexadecimal de un archivo binario."""
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def sha256_bytes(content: bytes) -> str:
    """Calcula hash SHA-256 en hexadecimal de un buffer en memoria."""
    return hashlib.sha256(content).hexdigest()


def write_json_atomic(path: Path, payload: Any) -> None:
    """Escribe JSON UTF-8 formateado de manera determinística y atómica."""
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = path.with_suffix(path.suffix + ".tmp")
    text = json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=False)
    tmp_path.write_text(text + "\n", encoding="utf-8")
    os.replace(tmp_path, path)


def read_json_if_exists(path: Path, default: Any = None) -> Any:
    """Lee JSON si existe; en caso contrario retorna `default`."""
    if not path.exists():
        return default
    return json.loads(path.read_text(encoding="utf-8"))


def clean_whitespace(text: str) -> str:
    """Colapsa espacios múltiples y saltos de línea preservando legibilidad."""
    return re.sub(r"\s+", " ", text or "").strip()


def make_boletin_id(anio: int | None, numero_ben: int | None, semana: int | None, filename: str) -> str:
    """Genera identificador estable de boletín a partir de sus claves oficiales."""
    if numero_ben is not None and semana is not None and anio is not None:
        return f"BEN-{numero_ben:03d}-SE{semana:02d}-{anio}"
    if numero_ben is not None and anio is not None:
        return f"BEN-{numero_ben:03d}-{anio}"
    stem = re.sub(r"[^a-zA-Z0-9_-]+", "_", Path(filename).stem).strip("_")
    return f"BEN-{stem.upper()}"
