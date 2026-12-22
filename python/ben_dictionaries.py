"""Diccionarios controlados y parser numérico determinístico para BEN.

Contiene catálogos cerrados de:
- Jurisdicciones de la República Argentina (24 provincias + Total País)
- Enfermedades y eventos epidemiológicos de notificación obligatoria / vigilancia
- Tipos de métricas epidemiológicas mutuamente excluyentes
- Parser determinístico de números en formato argentino y unidad de medida

No utiliza inteligencia artificial ni inferencias probabilísticas.
"""

from __future__ import annotations

import re
from typing import Dict, List, Optional, Tuple


# Catálogo canónico de jurisdicciones (alineado con R/utils.R y geoAr)
JURISDICCION_PATTERNS: List[Tuple[str, str]] = [
    ("Total País", r"\b(?:total\s+(?:del\s+)?pa[íi]s|argentina|nivel\s+nacional|en\s+el\s+pa[íi]s)\b"),
    ("CABA", r"\b(?:caba|ciudad\s+aut[oó]noma\s+de\s+buenos\s+aires|ciudad\s+de\s+buenos\s+aires)\b"),
    ("Buenos Aires", r"(?:provincia\s+de\s+)?\bbuenos\s+aires\b|\bpba\b|\bconurbano\b|\bamba\b"),
    ("Catamarca", r"\bcatamarca\b"),
    ("Chaco", r"\bchaco\b"),
    ("Chubut", r"\bchubut\b"),
    ("Córdoba", r"\bc[oó]rdoba\b"),
    ("Corrientes", r"\bcorrientes\b"),
    ("Entre Ríos", r"\bentre\s+r[íi]os\b"),
    ("Formosa", r"\bformosa\b"),
    ("Jujuy", r"\bjujuy\b"),
    ("La Pampa", r"\bla\s+pampa\b"),
    ("La Rioja", r"\bla\s+rioja\b"),
    ("Mendoza", r"\bmendoza\b"),
    ("Misiones", r"\bmisiones\b"),
    ("Neuquén", r"\bneuqu[eé]n\b"),
    ("Río Negro", r"\br[íi]o\s+negro\b"),
    ("Salta", r"\bsalta\b"),
    ("San Juan", r"\bsan\s+juan\b"),
    ("San Luis", r"\bsan\s+luis\b"),
    ("Santa Cruz", r"\bsanta\s+cruz\b"),
    ("Santa Fe", r"\bsanta\s+fe\b"),
    ("Santiago del Estero", r"\bsantiago\s+del\s+estero\b"),
    ("Tierra del Fuego", r"\btierra\s+del\s+fuego(?:\s*,\s*ant[aá]rtida.*)?\b"),
    ("Tucumán", r"\btucum[aá]n\b"),
]

PROVINCIAS_COMPILED = [
    (nombre, re.compile(patron, re.IGNORECASE))
    for nombre, patron in JURISDICCION_PATTERNS
]


# Diccionario controlado de eventos sanitarios y enfermedades
EVENTOS_DICCIONARIO: List[Dict[str, str]] = [
    {
        "evento_sanitario": "Arbovirus",
        "enfermedad": "Dengue",
        "patron": r"\bdengue\b",
    },
    {
        "evento_sanitario": "Arbovirus",
        "enfermedad": "Chikungunya",
        "patron": r"\bchikungunya\b",
    },
    {
        "evento_sanitario": "Arbovirus",
        "enfermedad": "Fiebre amarilla",
        "patron": r"\bfiebre\s+amarilla\b",
    },
    {
        "evento_sanitario": "Arbovirus",
        "enfermedad": "Zika",
        "patron": r"\bzika\b",
    },
    {
        "evento_sanitario": "Arbovirus",
        "enfermedad": "Fiebre de Oropouche",
        "patron": r"\boropouche\b",
    },
    {
        "evento_sanitario": "Encefalitis arboviral",
        "enfermedad": "Encefalitis Equina del Oeste",
        "patron": r"\bencefalitis\s+equina(?:\s+del\s+oeste)?\b",
    },
    {
        "evento_sanitario": "Infecciones respiratorias agudas",
        "enfermedad": "Enfermedad Tipo Influenza (ETI)",
        "patron": r"\benfermedad\s+tipo\s+influenza\b|\beti\b",
    },
    {
        "evento_sanitario": "Infecciones respiratorias agudas",
        "enfermedad": "Bronquiolitis en menores de 2 años",
        "patron": r"\bbronquiolitis\b",
    },
    {
        "evento_sanitario": "Infecciones respiratorias agudas",
        "enfermedad": "Neumonía",
        "patron": r"\bneumon[íi]as?\b",
    },
    {
        "evento_sanitario": "Infecciones respiratorias agudas",
        "enfermedad": "Influenza",
        "patron": r"\binfluenza\b|\bgripe\b",
    },
    {
        "evento_sanitario": "Infecciones respiratorias agudas",
        "enfermedad": "Virus Sincicial Respiratorio (VSR)",
        "patron": r"\bvirus\s+sincicial\s+respiratorio\b|\bvsr\b",
    },
    {
        "evento_sanitario": "Infecciones respiratorias agudas",
        "enfermedad": "COVID-19",
        "patron": r"\bcovid[\s-]*19\b|\bsars[\s-]*cov[\s-]*2\b",
    },
    {
        "evento_sanitario": "Enfermedades inmunoprevenibles",
        "enfermedad": "Sarampión",
        "patron": r"\bsarampi[oó]n\b",
    },
    {
        "evento_sanitario": "Enfermedades inmunoprevenibles",
        "enfermedad": "Coqueluche (tos convulsa)",
        "patron": r"\bcoqueluche\b|\btos\s+convulsa\b",
    },
    {
        "evento_sanitario": "Enfermedades inmunoprevenibles",
        "enfermedad": "Meningoencefalitis / Enfermedad meningocócica",
        "patron": r"\bmeningoencefalitis\b|\bmeningoc[oó]cica\b|\bmeningitis\b",
    },
    {
        "evento_sanitario": "Enfermedades transmitidas por alimentos y agua",
        "enfermedad": "Diarreas agudas",
        "patron": r"\bdiarreas?\s+agudas?\b",
    },
    {
        "evento_sanitario": "Enfermedades transmitidas por alimentos y agua",
        "enfermedad": "Síndrome Urémico Hemolítico (SUH)",
        "patron": r"\bs[íi]ndrome\s+ur[eé]mico\s+hemol[íi]tico\b|\bsuh\b",
    },
    {
        "evento_sanitario": "Enfermedades transmitidas por alimentos y agua",
        "enfermedad": "Botulismo",
        "patron": r"\bbotulismo\b",
    },
    {
        "evento_sanitario": "Enfermedades transmitidas por alimentos y agua",
        "enfermedad": "Triquinosis",
        "patron": r"\btriquinosis\b",
    },
    {
        "evento_sanitario": "Zoonosis y animales ponzoñosos",
        "enfermedad": "Hantavirus",
        "patron": r"\bhantavirus\b",
    },
    {
        "evento_sanitario": "Zoonosis y animales ponzoñosos",
        "enfermedad": "Leptospirosis",
        "patron": r"\bleptospirosis\b",
    },
    {
        "evento_sanitario": "Zoonosis y animales ponzoñosos",
        "enfermedad": "Psitacosis",
        "patron": r"\bpsitacosis\b",
    },
    {
        "evento_sanitario": "Zoonosis y animales ponzoñosos",
        "enfermedad": "Ofidismo / Accidentes con animales ponzoñosos",
        "patron": r"\bofidismo\b|\bescorpionismo\b|\balacranismo\b|\barane[íi]smo\b",
    },
    {
        "evento_sanitario": "Zoonosis y animales ponzoñosos",
        "enfermedad": "Rabia",
        "patron": r"\brabia\s+(?:humana|animal|paresente)\b|\bvigilancia\s+de\s+rabia\b",
    },
    {
        "evento_sanitario": "Infecciones de transmisión sexual y tuberculosis",
        "enfermedad": "Sífilis",
        "patron": r"\bs[íi]filis\b",
    },
    {
        "evento_sanitario": "Infecciones de transmisión sexual y tuberculosis",
        "enfermedad": "VIH",
        "patron": r"\bvih\b",
    },
    {
        "evento_sanitario": "Infecciones de transmisión sexual y tuberculosis",
        "enfermedad": "Tuberculosis",
        "patron": r"\btuberculosis\b",
    },
    {
        "evento_sanitario": "Eventos emergentes / alertas internacionales",
        "enfermedad": "Mpox (viruela símica)",
        "patron": r"\bmpox\b|\bviruela\s+s[íi]mica\b",
    },
    {
        "evento_sanitario": "Eventos emergentes / alertas internacionales",
        "enfermedad": "Cólera",
        "patron": r"\bc[oó]lera\b",
    },
]

EVENTOS_COMPILED = [
    {**item, "regex": re.compile(item["patron"], re.IGNORECASE)}
    for item in EVENTOS_DICCIONARIO
]


def detect_jurisdictions(text: str) -> List[str]:
    """Detecta jurisdicciones mencionadas en un texto evitando colisiones CABA vs PBA."""
    found: List[str] = []
    cleaned = text or ""
    # Si aparece explícitamente CABA o Ciudad de Buenos Aires, evitar falso positivo de "Buenos Aires" solo en ese fragmento
    mask_text = re.sub(
        r"\b(?:ciudad\s+aut[oó]noma\s+de\s+buenos\s+aires|ciudad\s+de\s+buenos\s+aires)\b",
        " CABA ",
        cleaned,
        flags=re.IGNORECASE,
    )
    for nombre, regex in PROVINCIAS_COMPILED:
        if regex.search(mask_text):
            found.append(nombre)
    return found


def detect_events(text: str) -> List[Dict[str, str]]:
    """Identifica enfermedades y eventos del diccionario controlado presentes en un texto."""
    matches: List[Dict[str, str]] = []
    seen = set()
    for item in EVENTOS_COMPILED:
        if item["regex"].search(text or ""):
            key = (item["evento_sanitario"], item["enfermedad"])
            if key not in seen:
                seen.add(key)
                matches.append(
                    {
                        "evento_sanitario": item["evento_sanitario"],
                        "enfermedad": item["enfermedad"],
                    }
                )
    return matches


def parse_ar_number(token: str, es_tasa: bool = False) -> Tuple[Optional[float], bool]:
    """Convierte números en notación argentina sin confundir separador de miles con decimal.

    Retorna `(valor_float, es_ambiguo)`:
    - `1.234` o `12.345` en conteos enteros -> `1234` (miles argentinos)
    - `12,4` o `1.234,56` -> `12.4` / `1234.56`
    - `12.4` (un punto con 1 o 2 decimales cuando `es_tasa=True`) -> `12.4`
    - Si en un conteo de casos aparece `12.3` o `1.23` (ambigüedad punto decimal vs miles mal truncado),
      marca `es_ambiguo=True` para no publicar sin revisión manual.
    """
    raw = (token or "").strip()
    if not raw or not re.match(r"^\d+(?:[.,]\d+)*$", raw):
        return None, True

    # Caso 1: formato con punto de miles y coma decimal (ej. 1.234,56)
    if re.match(r"^\d{1,3}(?:\.\d{3})+,\d+$", raw):
        return float(raw.replace(".", "").replace(",", ".")), False

    # Caso 2: formato con coma de miles anglosajona y punto decimal (raro en MSAL, detectar si exacto)
    if re.match(r"^\d{1,3}(?:,\d{3})+\.\d+$", raw):
        return float(raw.replace(",", "")), False

    # Caso 3: solo comas
    if "," in raw and "." not in raw:
        parts = raw.split(",")
        if len(parts) == 2 and len(parts[1]) in (1, 2):
            return float(raw.replace(",", ".")), False
        return None, True

    # Caso 4: solo puntos
    if "." in raw and "," not in raw:
        parts = raw.split(".")
        # Múltiples grupos de exactamente 3 dígitos: separador de miles (ej. 12.345 o 1.234.567)
        if len(parts) >= 2 and all(len(p) == 3 for p in parts[1:]) and 1 <= len(parts[0]) <= 3:
            if not es_tasa:
                return float(raw.replace(".", "")), False
            # En tasas, "100.000" o "1.234" podría ser mil o decimal: si < 3 dígitos después es decimal; con 3 y es_tasa marcamos ambigüedad si no termina en .000
            return None, True
        # Punto seguido de 1 o 2 dígitos
        if len(parts) == 2 and len(parts[1]) in (1, 2):
            if es_tasa:
                return float(raw), False
            # En conteo absoluto no debería haber decimales -> marcar ambiguo
            return float(raw), True
        return None, True

    # Caso 5: entero puro
    return float(int(raw)), False
