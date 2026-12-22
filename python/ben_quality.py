"""Controles de calidad y deduplicación para registros extraídos del BEN.

Reglas estrictas sin IA:
- Nunca publicar extracciones incompletas o con errores como `validado`.
- Diferenciar estados: `extraido_automaticamente`, `requiere_revision_manual`,
  `revisado`, `validado`, `error_extraccion`.
- Evitar confusión entre sospechosos, confirmados y notificados, y entre tasas y absolutos.
"""

from __future__ import annotations

from collections import OrderedDict
from typing import Any, Dict, List, Tuple


ESTADOS_VALIDACION = (
    "extraido_automaticamente",
    "requiere_revision_manual",
    "revisado",
    "validado",
    "error_extraccion",
)


def deduplicate_records(records: List[Dict[str, Any]]) -> Tuple[List[Dict[str, Any]], int]:
    """Elimina duplicados exactos por clave compuesta trazable."""
    seen: OrderedDict[Tuple[Any, ...], Dict[str, Any]] = OrderedDict()
    dups = 0
    for rec in records:
        key = (
            rec.get("boletin_id"),
            rec.get("pagina_pdf"),
            rec.get("seccion_origen"),
            rec.get("enfermedad"),
            rec.get("jurisdiccion"),
            rec.get("indicador"),
            rec.get("valor"),
            rec.get("unidad"),
            rec.get("texto_origen"),
        )
        if key in seen:
            dups += 1
        else:
            seen[key] = rec
    return list(seen.values()), dups


def validate_bulletin_quality(
    bulletin_meta: Dict[str, Any],
    doc_info: Dict[str, Any],
    events: List[Dict[str, Any]],
    indicators: List[Dict[str, Any]],
) -> Dict[str, Any]:
    """Evalúa integridad documental y consistencia epidemiológica de un boletín."""
    warnings: List[str] = []
    errors: List[str] = []

    if doc_info.get("error"):
        errors.append(f"Error de lectura/extracción: {doc_info['error']}")

    num_pages = doc_info.get("num_paginas", 0)
    if num_pages <= 0:
        errors.append("El documento PDF no tiene páginas legibles.")

    chars_prom = doc_info.get("caracteres_promedio_por_pagina", 0.0)
    requiere_ocr = bool(doc_info.get("requiere_ocr", False))
    ocr_aplicado = bool(doc_info.get("ocr_aplicado", False))
    if requiere_ocr and not ocr_aplicado:
        warnings.append(
            f"PDF posiblemente escaneado ({chars_prom:.1f} car./pág.); Tesseract no disponible localmente."
        )

    if bulletin_meta.get("numero_ben") is None or bulletin_meta.get("semana_epidemiologica") is None:
        warnings.append("No se pudo identificar número BEN o semana epidemiológica completa.")

    if not doc_info.get("periodo_referencia"):
        warnings.append("Período epidemiológico de referencia ausente o no reconocido automáticamente.")

    clean_indicators, dup_count = deduplicate_records(indicators)
    if dup_count > 0:
        warnings.append(f"Se filtraron {dup_count} registros duplicados durante control de calidad.")

    missing_unit = sum(1 for r in clean_indicators if not r.get("unidad"))
    ambiguous_num = sum(1 for r in clean_indicators if r.get("estado_validacion") == "requiere_revision_manual")
    if missing_unit > 0:
        warnings.append(f"{missing_unit} registros sin unidad de medida explícita.")
    if ambiguous_num > 0:
        warnings.append(f"{ambiguous_num} indicadores marcados para revisión manual por ambigüedad numérica o contextual.")

    # Estado global del boletín: nunca marcar automáticamente como `validado`
    if errors:
        estado_global = "error_extraccion"
    elif requiere_ocr and not ocr_aplicado:
        estado_global = "requiere_revision_manual"
    elif not clean_indicators and not events:
        estado_global = "requiere_revision_manual"
        warnings.append("No se extrajeron eventos ni indicadores estructurados con las reglas actuales.")
    elif ambiguous_num > 0 and len(clean_indicators) == ambiguous_num:
        estado_global = "requiere_revision_manual"
    else:
        estado_global = "extraido_automaticamente"

    return {
        "estado_validacion": estado_global,
        "advertencias": warnings,
        "errores": errors,
        "duplicados_removidos": dup_count,
        "indicadores_limpios": clean_indicators,
        "total_indicadores": len(clean_indicators),
        "total_indicadores_revision_manual": ambiguous_num,
        "total_eventos": len(events),
    }
