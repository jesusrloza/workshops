#!/usr/bin/env python3
"""Genera la portada: index.html en la raíz y las imágenes del README (docs/portada/).

Lee <taller>/workshop.toml de cada carpeta (nombre, icono, resumen, nivel, duración, estado).
Uso:  python3 _shared/build-index.py
"""
from __future__ import annotations

import base64
import html
import os
import sys
import textwrap
import tomllib
from pathlib import Path

SHARED = Path(__file__).resolve().parent
REPO = SHARED.parent

sys.path.insert(0, str(SHARED))
from icons import I_MOON, I_SUN, LUCIDE, icon  # noqa: E402

ORDER = {"disponible": 0, "en construcción": 1}


def accent_attr(c: dict) -> str:
    """El acento del taller ([theme] de su workshop.toml) en su tarjeta; sin [theme], el de style.css."""
    t = c.get("theme", {})
    css = "".join(f"--{k}: light-dark({t[k][0]}, {t[k][1]});" for k in ("accent", "accent-soft", "accent-text") if k in t)
    return f' style="{css}"' if css else ""


def glyph(name: str, x: float, y: float, size: float, color: str) -> str:
    return (f'<g transform="translate({x} {y}) scale({size / 24})" fill="none" stroke="{color}" stroke-width="2" '
            f'stroke-linecap="round" stroke-linejoin="round">{LUCIDE[name]}</g>')


def colors(c: dict) -> tuple[str, str]:
    """Acento y fondo suave del taller, en su versión oscura (las imágenes llevan fondo oscuro)."""
    t = c.get("theme", {})
    return t.get("accent", ["", "#a78bfa"])[1], t.get("accent-soft", ["", "#2a2050"])[1]


def board_h(shops: list[dict]) -> int:
    """Alto del tablero: filas de tres fichas; con tres filas o menos, 420."""
    return max(420, 36 + 128 * -(-len(shops) // 3))


def board(shops: list[dict]) -> str:
    """El tablero de herramientas: una ficha colgada por taller. Punteada si está en construcción."""
    out = [f'<circle cx="{x}" cy="{y}" r="2.5" fill="#fff" opacity=".13"/>' for y in range(20, board_h(shops), 38) for x in range(20, 740, 38)]
    for i, c in enumerate(shops):
        x, y, (fg, bg) = 14 + i % 3 * 242, 34 + i // 3 * 128, colors(c)
        dash = "" if c.get("status") == "disponible" else ' stroke-dasharray="7 6"'
        lines = textwrap.wrap(c["name"], 13, break_long_words=False)
        name = "".join(f'<tspan x="74" dy="{0 if j == 0 else 22}">{html.escape(t)}</tspan>' for j, t in enumerate(lines))
        out.append(f'<g transform="translate({x} {y}) rotate({(-1.2, .8, -.5, 1.1)[i % 4]} 112 0)">'
                   f'<path d="M112 -16V6" stroke="#cfc8e6" stroke-width="5" stroke-linecap="round"/>'
                   f'<rect y="4" width="226" height="98" rx="14" fill="{bg}" stroke="{fg}" stroke-width="2.5"{dash}/>'
                   f'{glyph(c["icon"], 18, 32, 42, fg)}'
                   f'<text y="{59 - (len(lines) - 1) * 11}" fill="#fff" font-size="19" font-weight="650">{name}</text></g>')
    return "".join(out)


def images(shops: list[dict]) -> None:
    """Imágenes del README: GitHub quita el CSS, así que cada SVG lleva su fuente y sus colores."""
    out = REPO / "docs" / "portada"
    out.mkdir(exist_ok=True)
    font = base64.b64encode((SHARED / "assets/fonts/atkinson-hyperlegible-next-latin-wght-normal.woff2").read_bytes()).decode()
    h = board_h(shops)
    (out / "portada.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 {h}" role="img" aria-labelledby="t">'
        f'<title id="t">Talleres para aprender haciendo: {html.escape(", ".join(c["name"] for c in shops))}</title>'
        f"<style>@font-face{{font-family:A;src:url(data:font/woff2;base64,{font});font-weight:200 800}}text{{font-family:A,system-ui,sans-serif}}</style>"
        f'<rect width="1200" height="{h}" rx="18" fill="#1b1533"/><g transform="translate(0 {(h - 420) // 2})">'
        '<text fill="#fff" font-weight="750" font-size="76" letter-spacing="-2"><tspan x="48" y="150">Aprende</tspan><tspan x="48" y="228">haciendo</tspan></text>'
        '<text fill="#d9d2f0" font-size="25"><tspan x="50" y="284">Talleres prácticos en español.</tspan><tspan x="50" y="318">Ejecuta, comprueba y repite.</tspan></text></g>'
        f'<g transform="translate(446 0)">{board(shops)}</g></svg>\n')
    for c in shops:
        fg, bg = colors(c)
        (out / f'{c["dir"]}.svg').write_text(
            f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 56 56"><rect width="56" height="56" rx="13" fill="{bg}"/>{glyph(c["icon"], 13, 13, 30, fg)}</svg>\n')


def main() -> None:
    shops = []
    for f in sorted(REPO.glob("*/workshop.toml")):
        c = tomllib.loads(f.read_text())
        c["dir"] = f.parent.name
        shops.append(c)
    shops.sort(key=lambda c: (ORDER.get(c.get("status", ""), 9), c["dir"]))
    by_dir = {c["dir"]: c for c in shops}

    def card(c: dict, num: str = "") -> str:
        ready = c.get("status") == "disponible"
        n = f'<span class="card-num">{num}</span>' if num else ""
        return (f'<a class="card" href="{c["dir"]}/docs/index.html"{accent_attr(c)}>{n}'
                f'<span class="card-icon">{icon(c["icon"])}</span>'
                f'<strong>{html.escape(c["name"])}</strong>'
                f'<span class="card-tags"><span class="card-status{" ready" if ready else ""}">{html.escape(c.get("status", ""))}</span>'
                f'<span class="card-status">{html.escape(c.get("red", "offline"))}</span></span>'
                f'<span class="card-desc">{html.escape(c.get("summary", ""))}</span>'
                f'<span class="card-meta">{html.escape(c.get("level", ""))} · {html.escape(c.get("duration", ""))}</span></a>')

    # Rutas: talleres en orden; un paso sin carpeta es un taller planeado («próximamente»)
    cfg = tomllib.loads((SHARED / "rutas.toml").read_text())
    base = [by_dir[d] for d in cfg.get("base", []) if d in by_dir]
    used = {c["dir"] for c in base}
    routes = []
    for r in cfg.get("ruta", []):
        items = []
        for i, step in enumerate(r["steps"], 1):
            if step in by_dir:
                used.add(step)
                items.append(f"<li>{card(by_dir[step], str(i))}</li>")
            else:
                items.append(f'<li><div class="card ghost"><span class="card-num">{i}</span>'
                             f'<span class="card-icon">{icon("hammer")}</span><strong>{html.escape(step)}</strong>'
                             f'<span class="card-status">próximamente</span></div></li>')
        routes.append(f'<h3>{html.escape(r["name"])}</h3><ol class="route">{"".join(items)}</ol>')
    loose = [card(c) for c in shops if c["dir"] not in used]
    sections = []
    if base:
        sections.append('<section class="track"><h2>La base</h2><p>Lo usan varios talleres: si es tu primera vez con contenedores, empieza aquí.</p>'
                        f'<div class="cards">{"".join(card(c) for c in base)}</div></section>')
    if routes:
        sections.append('<section class="track"><h2>Rutas</h2><p>Los talleres de cada ruta se hacen en orden: cada uno parte de lo que montaste en el anterior.</p>'
                        f'{"".join(routes)}</section>')
    if loose:
        sections.append('<section class="track"><h2>Otros talleres</h2><p>Se hacen por su cuenta; sus requisitos están en cada tarjeta.</p>'
                        f'<div class="cards">{"".join(loose)}</div></section>')
    images(shops)
    page = f"""<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Talleres</title>
<meta name="description" content="Talleres prácticos en español de contenedores, redes, seguridad, Rust y agentes de IA, con verificación automática.">
<link rel="stylesheet" href="_shared/assets/style.css">
<style>.portada{{display:grid;grid-template-columns:minmax(0,5fr) minmax(0,7fr);gap:32px;align-items:center}}.portada svg{{width:100%;height:auto;display:block}}@media(max-width:900px){{.portada{{grid-template-columns:minmax(0,1fr)}}}}</style>
<script>try{{var t=localStorage.getItem('lab-theme');if(t)document.documentElement.dataset.theme=t}}catch(e){{}}</script>
</head>
<body>
<header class="topbar">
  <a class="brand" href="index.html"><span>{icon("wrench")}</span> Talleres</a>
  <button class="theme-btn" type="button" aria-label="Cambiar a tema oscuro" title="Cambiar a tema oscuro">{I_MOON}{I_SUN}</button>
</header>
<main id="main" class="portal">
  <article class="content home">
<section class="hero portada">
  <div>
  <p class="eyebrow">Talleres prácticos en español</p>
  <h1>Aprende <em>haciendo</em>.</h1>
  <p class="lead">Ejercicios guiados con el comando exacto, la salida esperada y un <code>check.sh</code> que verifica
  tu trabajo. Son libres: úsalos, compártelos o impártelos con tu equipo.</p>
  <p><a href="https://github.com/jesusrloza/workshops">Ver el repositorio en GitHub</a></p>
  </div>
  <svg viewBox="0 0 740 {board_h(shops)}" aria-hidden="true">{board(shops)}</svg>
</section>
{"".join(sections)}
<p>Próximos talleres e ideas: <a href="docs/ROADMAP.md">docs/ROADMAP.md</a>.</p>
  </article>
  <p class="src">Esta página se genera con <code>python3 _shared/build-index.py</code></p>
</main>
<script src="_shared/assets/app.js"></script>
</body>
</html>
"""
    (REPO / "index.html").write_text(page)
    print(f"✔ index.html con {len(shops)} taller(es)")


if __name__ == "__main__":
    os.chdir(REPO)
    main()
