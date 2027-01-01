"""Íconos SVG de los talleres: Lucide (licencia ISC, LICENSE-lucide.txt).

Los trazos viven en lucide.json (se añaden con vendor-lucide.py). Usan currentColor: toman el color del texto.
"""
import json
from pathlib import Path

LUCIDE = json.loads((Path(__file__).resolve().parent / "lucide.json").read_text())


def icon(name: str, cls: str = "") -> str:
    if name not in LUCIDE:
        raise SystemExit(f"ícono {name!r}: no está en lucide.json (añádelo con _shared/vendor-lucide.py)")
    return (f'<svg class="icon i-{name} {cls}" viewBox="0 0 24 24" width="18" height="18" fill="none" '
            f'stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" '
            f'aria-hidden="true">{LUCIDE[name]}</svg>')


I_SUN = icon("sun")
I_MOON = icon("moon")
I_MENU = icon("menu")
I_COPY = icon("copy")
I_CHECK = icon("check")
