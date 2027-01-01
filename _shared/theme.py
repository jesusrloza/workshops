"""Paleta de un taller: los tokens de _shared/assets/style.css más los que cambia [theme] en su workshop.toml.

[theme] da cada token como [claro, oscuro], p. ej.  accent = ["#0e7490", "#22d3ee"].
check() revisa el contraste (WCAG) de los pares que llevan texto o bordes y para el build si alguno no llega.
"""
from __future__ import annotations

import re
from pathlib import Path

CSS = Path(__file__).resolve().parent / "assets" / "style.css"

# (texto o borde, fondo, mínimo): 4.5 para texto, 3 para bordes y controles (WCAG 1.4.3 y 1.4.11)
PAIRS = [
    ("text", "bg", 4.5), ("text", "surface", 4.5), ("muted", "surface", 4.5), ("muted", "bg", 4.5),
    ("accent-text", "bg", 4.5), ("accent-text", "surface", 4.5), ("accent-text", "accent-soft", 4.5),
    ("code-text", "code-bg", 4.5), ("code-muted", "code-bg", 4.5), ("code-prompt", "code-bg", 4.5),
    ("text", "goal-bg", 4.5), ("dg-text", "dg-p-fill", 4.5),
    ("accent", "surface", 3), ("accent", "bg", 3), ("goal", "goal-bg", 3), ("dg-p", "dg-box", 3),
    ("dg-ok", "dg-box", 3), ("dg-r", "dg-box", 3),   # flechas de permitido y bloqueado
    # La banda (barra superior, portada): --code-bg con hasta un 50 % de acento en lo más intenso del degradado
    ("code-text", "band", 4.5), ("code-text", "band-2", 4.5),
]


def _tokens(css: str) -> tuple[dict[str, str], dict[str, str]]:
    """Los colores de `:root {`: `--k: #hex` vale en los dos modos; `--k: light-dark(#claro, #oscuro)`, en cada uno."""
    body = css[css.index(":root {"):].split("{", 1)[1].split("}", 1)[0]
    light, dark = {}, {}
    for k, lv, dv, both in re.findall(r"--([\w-]+):\s*(?:light-dark\((#[0-9a-fA-F]{3,8}),\s*(#[0-9a-fA-F]{3,8})\)|(#[0-9a-fA-F]{3,8})\b)", body):
        light[k], dark[k] = (lv, dv) if lv else (both, both)
    return light, dark


def palettes(theme: dict) -> tuple[dict[str, str], dict[str, str]]:
    """Valores finales (claro, oscuro): los de style.css con los de [theme] encima."""
    light, dark = _tokens(CSS.read_text())
    for name, (lv, dv) in theme.items():
        if name not in light:
            raise SystemExit(f"[theme]: --{name} no existe en style.css")
        light[name], dark[name] = lv, dv
    for p in (light, dark):
        p["band"], p["band-2"] = mix(p["code-bg"], p["accent"], 0.5), mix(p["code-bg"], p["accent-2"], 0.5)
    return light, dark


def mix(a: str, b: str, t: float) -> str:
    """Como color-mix(in srgb, a, b t)."""
    ca, cb = (_rgb(x) for x in (a, b))
    return "#" + "".join(f"{round(x * (1 - t) + y * t):02x}" for x, y in zip(ca, cb, strict=True))


def _rgb(hex_: str) -> list[int]:
    h = hex_.lstrip("#")
    h = "".join(c * 2 for c in h) if len(h) == 3 else h[:6]
    return [int(h[i:i + 2], 16) for i in (0, 2, 4)]


def _lum(hex_: str) -> float:
    c = [x / 255 for x in _rgb(hex_)]
    r, g, b = (x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a: str, b: str) -> float:
    hi, lo = sorted((_lum(a), _lum(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


assert mix("#000000", "#ffffff", 0.5) == "#808080"
assert round(contrast("#000", "#fff"), 1) == 21.0 and 4.4 < contrast("#777777", "#ffffff") < 4.5


def report(theme: dict) -> list[tuple[str, str, float, float, float]]:
    """(primer plano, fondo, mínimo, contraste claro, contraste oscuro) de cada par de PAIRS."""
    light, dark = palettes(theme)
    return [(f, b, m, contrast(light[f], light[b]), contrast(dark[f], dark[b])) for f, b, m in PAIRS]


def check(theme: dict) -> None:
    bad = [f"  --{f} sobre --{b}: {lc:.2f} claro / {dc:.2f} oscuro (mínimo {m})"
           for f, b, m, lc, dc in report(theme) if min(lc, dc) < m]
    if bad:
        raise SystemExit("[theme]: contraste insuficiente\n" + "\n".join(bad))


def style_tag(theme: dict) -> str:
    """<style> que va después de assets/style.css: mismo selector, así que gana por orden."""
    if not theme:
        return ""
    return "<style>:root{" + "".join(f"--{k}:light-dark({v[0]},{v[1]});" for k, v in theme.items()) + "}</style>"
