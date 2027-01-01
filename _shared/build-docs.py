#!/usr/bin/env python3
"""Genera el sitio HTML de docs/ de un taller a partir de sus Markdown.

Fuentes:  <taller>/workshop.toml, <taller>/docs/md/*.md  y  <taller>/exercises/NN-*/README.md
Salida:   <taller>/docs/*.html  (sin dependencias externas, funciona offline con file://)
          y una copia de _shared/assets/{style.css,app.js} en <taller>/docs/assets/

Uso:  python3 _shared/build-docs.py <taller>
      (cada taller trae scripts/build-docs.py, que llama a este con su carpeta)

Soporta el subconjunto de Markdown que usa el lab: títulos, párrafos, listas,
tablas, bloques de código (```console con '$ ' = comando), citas/callouts,
imágenes SVG de docs/assets/diagrams (se incrustan inline), <details> y enlaces.

Extras propios del lab:
- ```anatomia: primera línea = un comando; las siguientes, "pieza → explicación".
  En el HTML, cada pieza se numera y colorea dentro del comando.
- ```predice y ```repaso: una pregunta y sus opciones, "( ) opción → por qué" y "(x)" en la correcta.
  Con predice, la salida del bloque ```console que va justo después queda tapada hasta responder.
- Glosario (docs/md/glosario.md): la primera aparición de cada término en cada
  página se convierte en un "toggletip" (botón + popover) con su definición.
"""
from __future__ import annotations

import html
import json
import os
import re
import shutil
import sys
import tomllib
from pathlib import Path

SHARED = Path(__file__).resolve().parent
sys.path.insert(0, str(SHARED))
ROOT = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
CFG = tomllib.loads((ROOT / "workshop.toml").read_text())
DOCS = ROOT / "docs"
MD = DOCS / "md"
EX = ROOT / "exercises"
DIAG = DOCS / "assets" / "diagrams"

# ---------------------------------------------------------------- páginas ---
GROUPS = [(g["name"], g["pages"]) for g in CFG["groups"]]
ICONS = {**CFG["icons"], "diseno": "palette"}  # nombres de Lucide (_shared/lucide.json)
# Prompts de los bloques ```console: "$" y los de las sesiones interactivas del taller
PROMPT = "|".join([r"\$", *CFG.get("docs", {}).get("prompts", [])])


from icons import I_CHECK, I_COPY, I_MENU, I_MOON, I_SUN, icon  # noqa: E402
import theme  # noqa: E402

THEME = CFG.get("theme", {})

COPY_BTN = f'<button class="copy" type="button">{I_COPY}{I_CHECK}<span>Copiar</span></button>'


def source_for(slug: str) -> Path:
    p = MD / f"{slug}.md"
    return p if p.exists() else EX / slug / "README.md"


ORDER = [s for _, slugs in GROUPS for s in slugs]


# ----------------------------------------------------------------- inline ---
def slugify(text: str) -> str:
    t = re.sub(r"<[^>]+>", "", text).lower()
    t = re.sub(r"[^\w\s-]", "", t, flags=re.UNICODE)
    return re.sub(r"[\s_]+", "-", t).strip("-")


def rewrite_link(url: str, src: Path) -> str:
    """Convierte enlaces entre Markdown en enlaces entre páginas HTML."""
    if re.match(r"^(https?:|mailto:|#)", url):
        return url
    path, _, frag = url.partition("#")
    target = (src.parent / path).resolve()
    frag = f"#{frag}" if frag else ""
    # README de un ejercicio -> página
    if target.name == "README.md" and target.parent.parent == EX:
        return f"{target.parent.name}.html{frag}"
    if target.suffix == ".md" and target.parent == MD:
        return f"{target.stem}.html{frag}"
    # cualquier otro archivo (dentro o fuera del taller) -> ruta relativa desde docs/
    return Path(os.path.relpath(target, DOCS)).as_posix() + frag


def inline(text: str, src: Path) -> str:
    codes: list[str] = []

    def keep_code(m):
        codes.append(f"<code>{html.escape(m.group(1))}</code>")
        return f"\x00{len(codes) - 1}\x00"

    text = re.sub(r"`([^`]+)`", keep_code, text)
    text = html.escape(text, quote=False)
    text = re.sub(r"&lt;(https?://[^\s&]+)&gt;", r'<a href="\1">\1</a>', text)
    text = re.sub(
        r"\[([^\]]+)\]\(([^)\s]+)\)",
        lambda m: f'<a href="{html.escape(rewrite_link(html.unescape(m.group(2)), src))}">{m.group(1)}</a>',
        text,
    )
    text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
    text = re.sub(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])", r"<em>\1</em>", text)
    return re.sub(r"\x00(\d+)\x00", lambda m: codes[int(m.group(1))], text)


# ------------------------------------------------------------------ código ---
def code_block(lang: str, lines: list[str]) -> str:
    if lang == "console":
        out, cont = [], False
        for ln in lines:
            m = re.match(rf"^({PROMPT}) (.*)$", ln)
            if m or cont:
                prompt, cmd = (m.group(1), m.group(2)) if m and not cont else ("", ln)
                p = f'<span class="prompt">{html.escape(prompt)} </span>' if prompt else ""
                out.append(f'<span class="cmd">{p}<span class="c">{html.escape(cmd)}</span></span>')
                cont = cmd.rstrip().endswith("\\")
            else:
                out.append(f'<span class="out">{html.escape(ln)}</span>')
        body = "\n".join(out)
        return (f'<div class="code console"><div class="code-bar"><span class="dots"><i></i><i></i><i></i></span>'
                f'<span class="lang">terminal</span>{COPY_BTN}</div>'
                f"<pre><code>{body}</code></pre></div>")
    if lang in ("anatomia", "anatomia-codigo"):
        return anatomy_block(lines, code=lang == "anatomia-codigo")
    if lang in ("predice", "repaso"):
        return quiz_block(lines, lang)
    label = {"dockerfile": "Containerfile", "yaml": "YAML", "ini": "Quadlet / systemd", "text": "texto",
             "nginx": "nginx", "toml": "TOML"}.get(lang, lang or "código")
    return (f'<div class="code"><div class="code-bar"><span class="lang">{html.escape(label)}</span>'
            f'{COPY_BTN}</div>'
            f'<pre><code>{html.escape(chr(10).join(lines))}</code></pre></div>')


def anatomy_block(lines: list[str], code: bool = False) -> str:
    """```anatomia (un comando) o ```anatomia-codigo (una línea de código): cada pieza numerada + leyenda."""
    lines = [ln for ln in lines if ln.strip()]
    is_cmd = not code
    cmd, parts = lines[0].removeprefix("$ ").strip(), []
    for ln in lines[1:]:
        piece, _, expl = ln.partition("→")
        parts.append((piece.strip(), expl.strip()))
    out, pos = [], 0
    for n, (piece, _) in enumerate(parts, 1):
        at = cmd.find(piece, pos)
        if at < 0:
            raise SystemExit(f"anatomía: no encuentro {piece!r} (en orden) dentro de: {cmd}")
        out.append(html.escape(cmd[pos:at]))
        out.append(f'<span class="part" data-n="{n}">{html.escape(piece)}</span>')
        pos = at + len(piece)
    out.append(html.escape(cmd[pos:]))
    legend = "".join(f'<li data-n="{n}"><code>{html.escape(p)}</code> {inline(e, ANATOMY_SRC)}</li>'
                     for n, (p, e) in enumerate(parts, 1))
    prompt = '<span class="prompt">$ </span>' if is_cmd else ""
    return (f'<figure class="anatomy"><div class="code console"><div class="code-bar"><span class="lang">'
            f'anatomía del {"comando" if is_cmd else "código"}</span>{COPY_BTN}</div>'
            f'<pre><code><span class="cmd">{prompt}<span class="c">{"".join(out)}</span></span>'
            f'</code></pre></div><ol class="parts">{legend}</ol></figure>')


QUIZ_N = 0   # para que cada pregunta tenga su grupo de radios


def quiz_block(lines: list[str], kind: str) -> str:
    """```predice o ```repaso: radios sin JS; style.css enseña la respuesta y destapa la salida con :has()."""
    global QUIZ_N
    QUIZ_N += 1
    q, *opts = [ln for ln in lines if ln.strip()]
    parsed = [re.match(r"^\(( |x)\) (.+?) → (.+)$", o) for o in opts]
    if not all(parsed) or [m.group(1) for m in parsed].count("x") != 1 or len(parsed) > 4:
        raise SystemExit(f"{kind}: hasta 4 opciones «( ) opción → por qué» y una sola (x), en: {q}")
    row = lambda cls, txt: (f'<label class="{cls}"><input type="radio" name="quiz-{QUIZ_N}" autocomplete="off"><span>{txt}</span></label>')
    labels = "".join(row("bien" if m.group(1) == "x" else "mal", inline(m.group(2), ANATOMY_SRC)) for m in parsed)
    whys = "".join(f"<p>{inline(m.group(3), ANATOMY_SRC)}</p>" for m in parsed)
    if kind == "predice":
        labels += row("paso", "No lo sé: enséñame la salida")
    return (f'<fieldset class="quiz {kind}"><legend>{inline(q, ANATOMY_SRC)}</legend>{labels}'
            f'<div class="quiz-why" aria-live="polite">{whys}</div></fieldset>')


ANATOMY_SRC = EX / "README.md"  # se actualiza en render() con el archivo que se está procesando


CAP_MAX = 110


def scroller(svg: str) -> str:
    """En pantallas estrechas el SVG no baja de un tamaño legible (depende de su ancho) y se desplaza de lado."""
    w = re.search(r'viewBox="0 0 (\d+)', svg).group(1)
    return f'<div class="dg-scroll" style="--w:{w}">{svg}</div>'


def anim_diagram(svg: str, name: str, alt: str) -> str:
    """Diagrama paso a paso: cada paso es un radio (funciona sin JS, con flechas del teclado); CSS mueve
    el paquete con :has(); app.js solo añade anterior, siguiente, reproducir y el anuncio del paso."""
    caps = json.loads(html.unescape(re.search(r'data-steps="([^"]*)"', svg).group(1)))
    n = len(caps)
    radios = "".join(f'<label><input type="radio" name="dg-{name}" value="{i}"{" checked" if i == 1 else ""}>'
                     f'<span class="dg-sr">Paso {i} de {n}</span></label>' for i in range(1, n + 1))
    for c in caps:  # subtítulo: hasta 2 líneas en escritorio; la caja toma la altura del más largo
        if len(c) > CAP_MAX:
            print(f"⚠️  {name}: subtítulo de {len(c)} caracteres (máx. {CAP_MAX}): {c[:40]}…", file=sys.stderr)
    lis = "".join(f'<li data-n="{i}/{n}">{html.escape(c)}</li>' for i, c in enumerate(caps, 1))
    return (f'<figure class="diagram-wrap dg-anim dg-{name}">{scroller(svg)}<ol class="dg-caps">{lis}</ol>'
            f'<div class="dg-controls"><button type="button" class="dg-btn dg-prev" aria-label="Paso anterior" hidden>◀</button>'
            f'<button type="button" class="dg-btn dg-play" hidden>▶ Reproducir</button>'
            f'<button type="button" class="dg-btn dg-next" aria-label="Paso siguiente" hidden>▶︎▏</button>'
            f'<fieldset class="dg-steps"><legend class="dg-sr">Pasos del diagrama</legend>{radios}</fieldset></div>'
            f'<p class="dg-sr dg-live" aria-live="polite"></p>'
            f'<figcaption>{html.escape(alt)}</figcaption></figure>')


def diagram(src_url: str, alt: str, src: Path) -> str:
    target = (src.parent / src_url).resolve()
    anim = target.with_name(target.stem + ".anim.svg")
    if target.parent == DIAG and anim.exists():
        return anim_diagram(anim.read_text(), target.stem, alt)
    if target.parent == DIAG and target.exists():
        svg = target.read_text()
        return f'<figure class="diagram-wrap">{scroller(svg)}<figcaption>{html.escape(alt)}</figcaption></figure>'
    return f'<figure><img src="{html.escape(rewrite_link(src_url, src))}" alt="{html.escape(alt)}"></figure>'


# ----------------------------------------------------------------- bloques ---
CALLOUTS = [("💡", "tip"), ("⚠️", "warn"), ("🐳", "docker"), ("🔁", "compare"), ("🐚", "shell"), ("**Objetivo:**", "goal")]
CALLOUT_ICONS = {"tip": "lightbulb", "warn": "triangle-exclamation-point", "docker": "container", "compare": "arrow-left-right", "shell": "terminal",
                 "goal": "target", "note": "info"}


def render(md: str, src: Path, slug: str) -> tuple[str, str, list[tuple[str, str]]]:
    global ANATOMY_SRC
    ANATOMY_SRC = src
    lines = md.splitlines()
    out: list[str] = []
    toc: list[tuple[str, str]] = []
    title = slug
    i = 0
    step = 0

    def para_end(ln: str) -> bool:
        return (not ln.strip() or ln.startswith(("#", "```", ">", "|", "<details", "</details", "<summary", "![", "---"))
                or re.match(r"^(\s*[-*] |\s*\d+\. )", ln) is not None)

    while i < len(lines):
        ln = lines[i]
        if not ln.strip():
            i += 1
            continue
        # código
        m = re.match(r"^```([\w-]*)", ln)
        if m:
            j = i + 1
            while j < len(lines) and not lines[j].startswith("```"):
                j += 1
            out.append(code_block(m.group(1), lines[i + 1:j]))
            i = j + 1
            continue
        # títulos
        m = re.match(r"^(#{1,4}) (.*)$", ln)
        if m:
            level, text = len(m.group(1)), m.group(2)
            if level == 1:
                title = re.sub(r"^\d+[a-z]? · ", "", text)
                out.append(f'<h1><span class="h1-icon">{icon(ICONS.get(slug, "file-text"))}</span> {inline(text, src)}</h1>')
            else:
                hid = slugify(text)
                if level == 3 and text.startswith("Paso "):
                    step += 1
                    out.append(f'<h3 id="{hid}" class="step"><label><input type="checkbox" class="step-check" '
                               f'data-key="{slug}:{step}"><span>{inline(text, src)}</span></label></h3>')
                else:
                    out.append(f'<h{level} id="{hid}">{inline(text, src)}</h{level}>')
                if level == 2:
                    toc.append((hid, re.sub(r"<[^>]+>", "", inline(text, src))))
            i += 1
            continue
        if ln.strip() == "---":
            out.append("<hr>")
            i += 1
            continue
        # imagen sola en una línea
        m = re.match(r"^!\[([^\]]*)\]\(([^)]+)\)\s*$", ln)
        if m:
            out.append(diagram(m.group(2), m.group(1), src))
            i += 1
            continue
        # html crudo (details)
        if ln.startswith(("<details", "</details", "<summary")):
            out.append(ln)
            i += 1
            continue
        # tabla
        if ln.startswith("|") and i + 1 < len(lines) and re.match(r"^\|[\s:|-]+\|$", lines[i + 1]):
            def cells(row: str) -> list[str]:
                # "\|" es una barra literal dentro de una celda (como en GitHub)
                parts = re.split(r"(?<!\\)\|", row.strip().strip("|"))
                return [c.strip().replace("\\|", "|") for c in parts]
            head = cells(ln)
            rows = []
            j = i + 2
            while j < len(lines) and lines[j].startswith("|"):
                rows.append(cells(lines[j]))
                j += 1
            th = "".join(f"<th>{inline(c, src)}</th>" for c in head)
            tb = "".join("<tr>" + "".join(f"<td>{inline(c, src)}</td>" for c in r) + "</tr>" for r in rows)
            out.append(f'<div class="table-wrap"><table><thead><tr>{th}</tr></thead><tbody>{tb}</tbody></table></div>')
            i = j
            continue
        # cita / callout
        if ln.startswith(">"):
            buf = []
            while i < len(lines) and lines[i].startswith(">"):
                buf.append(lines[i][1:].lstrip())
                i += 1
            text = " ".join(buf)
            cls, key = next(((c, k) for k, c in CALLOUTS if text.startswith(k)), ("note", ""))
            if not key.startswith("*"):  # el emoji del Markdown se cambia por el ícono
                text = text.removeprefix(key).lstrip()
            m = re.match(r"^\*\*(.+?):\*\*\s*(.*)$", text) if cls == "shell" else None
            if m:
                # "> 🐚 **Shell · X:** texto" -> plegable: quien ya sabe bash no tiene que leerlo
                out.append(f'<details class="callout shell"><summary>{icon("terminal", "c-icon")}{inline(m.group(1), src)}</summary>'
                           f'<p>{inline(m.group(2), src)}</p></details>')
            else:
                out.append(f'<aside class="callout {cls}">{icon(CALLOUT_ICONS[cls], "c-icon")}<p>{inline(text, src)}</p></aside>')
            continue
        # listas
        m = re.match(r"^(\s*)([-*]|\d+\.) ", ln)
        if m:
            ordered = m.group(2)[0].isdigit()
            items: list[str] = []
            while i < len(lines):
                m2 = re.match(r"^(\s*)([-*]|\d+\.) (.*)$", lines[i])
                if m2:
                    items.append(m2.group(3))
                elif lines[i].startswith("  ") and lines[i].strip() and items:
                    items[-1] += " " + lines[i].strip()
                else:
                    break
                i += 1
            tag = "ol" if ordered else "ul"
            out.append(f"<{tag}>" + "".join(f"<li>{inline(it, src)}</li>" for it in items) + f"</{tag}>")
            continue
        # párrafo
        buf = [ln]
        i += 1
        while i < len(lines) and not para_end(lines[i]):
            buf.append(lines[i])
            i += 1
        out.append(f"<p>{inline(' '.join(buf), src)}</p>")
    return title, "\n".join(out), toc


# ---------------------------------------------------------------- glosario ---
NO_TERMS = {"a", "code", "pre", "h1", "h2", "h3", "h4", "summary", "button", "svg", "figure", "th", "label", "fieldset", "nav",
            "script", "style", "figcaption", "span"}


def load_glossary() -> list[dict]:
    """Lee docs/md/glosario.md: '### Término', '*También:* `alias` · …' y un párrafo de definición."""
    src = MD / "glosario.md"
    entries, cur = [], None
    for ln in src.read_text().splitlines():
        if ln.startswith("### "):
            term = ln[4:].strip()
            cur = {"id": slugify(term), "term": term, "aliases": [t.strip() for t in term.split(" / ")], "def": ""}
            entries.append(cur)
        elif cur is None or not ln.strip() or ln.startswith("#"):
            if ln.startswith("## "):
                cur = None
        elif ln.startswith("*También:*"):
            cur["aliases"] += re.findall(r"`([^`]+)`", ln)
        elif not cur["def"]:
            cur["def"] = inline(ln.strip(), src)
    return entries


def variants(alias: str) -> set[str]:
    # Los acrónimos y nombres con mayúsculas internas (OCI, ConfigMap) van tal cual;
    # el resto vale con la inicial en mayúscula o en minúscula.
    if sum(c.isupper() for c in alias) > 1 or re.search(r"\d", alias):
        return {alias}
    return {alias, alias[:1].lower() + alias[1:], alias[:1].upper() + alias[1:]}


def add_terms(body: str, entries: list[dict]) -> str:
    """Marca la primera aparición de cada término del glosario (fuera de código, enlaces y títulos)."""
    by_alias = {v: e for e in entries for a in e["aliases"] for v in variants(a)}
    alts = "|".join(re.escape(a) for a in sorted(by_alias, key=len, reverse=True))
    # La puntuación pegada al término va con él, para que no salte sola a la línea siguiente
    pat = re.compile(rf"(?<![\w/.$-])({alts})(?![\w-])([.,;:)»!?]*)")
    used: set[str] = set()
    n = 0

    def tip(e: dict, label_html: str) -> str:
        nonlocal n
        n += 1
        used.add(e["id"])
        return (f'<button type="button" class="term" popovertarget="gl-{n}">{label_html}</button>'
                f'<span class="gloss" id="gl-{n}" popover><strong>{html.escape(e["term"])}</strong> {e["def"]} '
                f'<a href="glosario.html#{e["id"]}">Glosario →</a></span>')

    tokens = re.split(r"(<[^>]+>)", body)
    stack: list[str] = []
    out = []
    i = 0
    while i < len(tokens):
        tok = tokens[i]
        if tok.startswith("<"):
            m = re.match(r"<(/?)([a-zA-Z0-9]+)", tok)
            if m:
                name = m.group(2).lower()
                # `<code>subuid</code>` exacto también cuenta como término
                if (not m.group(1) and name == "code" and not any(t in NO_TERMS for t in stack)
                        and i + 2 < len(tokens) and tokens[i + 2] == "</code>"):
                    e = by_alias.get(html.unescape(tokens[i + 1]))
                    if e and e["id"] not in used:
                        out.append(tip(e, tok + tokens[i + 1] + "</code>"))
                        i += 3
                        continue
                if m.group(1):
                    if name in stack:
                        while stack and stack.pop() != name:
                            pass
                elif not tok.endswith("/>") and name not in {"br", "hr", "img", "input", "meta", "link", "i"}:
                    stack.append(name)
            out.append(tok)
        elif tok and not any(t in NO_TERMS for t in stack):
            def sub(m):
                e = by_alias[m.group(1)]
                if e["id"] in used:
                    return m.group(0)
                t = tip(e, m.group(1))
                return f'<span class="nw">{t}{m.group(2)}</span>' if m.group(2) else t
            out.append(pat.sub(sub, tok))
        else:
            out.append(tok)
        i += 1
    return "".join(out)


# ---------------------------------------------------------------- plantilla --
def num_of(slug: str) -> str:
    m = re.match(r"^\d+[a-z]?(?=-)", slug)
    return m.group(0) if m else ""


def nav_html(current: str, titles: dict[str, str]) -> str:
    parts = []
    for group, slugs in GROUPS:
        parts.append(f'<p class="nav-group">{html.escape(group)}</p><ul>')
        for s in slugs:
            num = num_of(s)
            cur = ' aria-current="page"' if s == current else ""
            parts.append(f'<li><a href="{s}.html"{cur} data-slug="{s}"><span class="nav-num">{num or icon(ICONS[s])}</span>'
                         f'<span class="nav-title">{html.escape(titles[s])}</span><span class="nav-done" aria-hidden="true"></span></a></li>')
        parts.append("</ul>")
    return "".join(parts)


def page(slug: str, title: str, body: str, toc, titles, steps: dict[str, int], src: str | None = None) -> str:
    idx = ORDER.index(slug) if slug in ORDER else -1
    prev_s = ORDER[idx - 1] if idx > 0 else None
    next_s = ORDER[idx + 1] if 0 <= idx < len(ORDER) - 1 else None
    pn = '<nav class="pager">'
    pn += (f'<a class="prev" href="{prev_s}.html"><small>← Anterior</small>{html.escape(titles[prev_s])}</a>'
           if prev_s else '<a class="prev" href="index.html"><small>← Inicio</small>Portada</a>')
    if next_s:
        pn += f'<a class="next" href="{next_s}.html"><small>Siguiente →</small>{html.escape(titles[next_s])}</a>'
    pn += "</nav>"
    src = src or source_for(slug).relative_to(ROOT).as_posix()
    toc_html = "".join(f'<li><a href="#{h}">{html.escape(t)}</a></li>' for h, t in toc)
    progress = (f'<div class="page-progress" data-slug="{slug}" data-steps="{steps.get(slug, 0)}">'
                f'<div class="bar"><span></span></div><small></small></div>') if steps.get(slug) else '<div class="page-progress"></div>'
    return SHELL.format(
        title=html.escape(title), nav=nav_html(slug, titles), body=body, pager=pn, src=src, rail=rail_html(slug, body),
        toc=f'<details class="toc" open><summary>En esta página</summary><ol>{toc_html}</ol></details>' if toc else "",
        progress=progress, steps=json.dumps(steps), **ICON_ARGS,
    )


def rail_html(slug: str, body: str) -> str:
    """Índice de pasos al margen, en las páginas de [docs] indice (solo se ve en pantallas anchas)."""
    if slug not in CFG.get("docs", {}).get("indice", []):
        return ""
    items = ""
    for level, hid, step, text in re.findall(r'<h([23]) id="([^"]+)"( class="step")?>(.*?)</h\1>', body):
        text = re.sub(r"<[^>]+>", "", text)
        if step:
            n, _, text = text.removeprefix("Paso ").partition(" — ")
            items += f'<li class="paso"><a href="#{hid}"><b>{n}</b><span>{text}</span></a></li>'
        elif level == "2":
            items += f'<li><a href="#{hid}">{text}</a></li>'
    return f'<nav class="rail" aria-label="En esta página"><ol>{items}</ol></nav>'


ICON_ARGS = {"i_home": icon("wrench"), "i_menu": I_MENU, "i_moon": I_MOON, "i_sun": I_SUN, "site": html.escape(CFG["name"]),
             "site_icon": icon(CFG["icon"]), "lab_id": json.dumps(CFG["id"]),
             "theme_css": theme.style_tag(THEME)}

SHELL = """<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} · {site}</title>
<link rel="stylesheet" href="assets/style.css">{theme_css}
<script>try{{var t=localStorage.getItem('lab-theme');if(t)document.documentElement.dataset.theme=t}}catch(e){{}}</script>
</head>
<body>
<a class="skip" href="#main">Saltar al contenido</a>
<header class="topbar">
  <button class="menu-btn" type="button" aria-label="Menú" aria-expanded="false">{i_menu}</button>
  <a class="brand" href="index.html"><span>{site_icon}</span> {site}</a>
  <a class="home-link" href="../../index.html" title="Ver todos los talleres">{i_home}<span>Talleres</span></a>
  <button class="theme-btn" type="button" aria-label="Cambiar a tema oscuro" title="Cambiar a tema oscuro">{i_moon}{i_sun}</button>
</header>
<div class="layout">
  <nav class="sidebar" aria-label="Módulos">{nav}</nav>
  <main id="main">
    {progress}
    <article class="content">
{body}
    </article>
    {toc}
    {rail}
    {pager}
    <p class="src">Fuente: <code>{src}</code> · Esta página se genera con <code>python3 scripts/build-docs.py</code> · <a href="diseno.html">Diseño</a></p>
  </main>
</div>
<script>window.LAB_ID={lab_id};window.LAB_STEPS={steps};</script>
<script src="assets/app.js"></script>
</body>
</html>
"""


def index_html(titles, steps, descs) -> str:
    home = CFG["home"]
    cards = []
    for group, slugs in GROUPS:
        cards.append(f'<section class="track"><h2>{html.escape(group)}</h2><div class="cards">')
        for s in slugs:
            num = num_of(s)
            st = steps.get(s, 0)
            meta = f"{st} pasos" if st else "lectura"
            cards.append(
                f'<a class="card" href="{s}.html" data-slug="{s}">'
                f'<span class="card-icon">{icon(ICONS[s])}</span>'
                f'<span class="card-num">{num}</span>'
                f'<strong>{html.escape(titles[s])}</strong>'
                f'<span class="card-desc">{html.escape(descs.get(s, ""))}</span>'
                f'<span class="card-meta">{meta}</span>'
                f'<span class="bar"><span></span></span></a>')
        cards.append("</div></section>")
    body = f"""
<section class="hero">
  <p class="eyebrow">{home["eyebrow"]}</p>
  <h1>{home["title_html"]}</h1>
  <p class="lead">{home["lead_html"]}</p>
  <div class="hero-progress"><div class="bar big"><span id="total-bar"></span></div><small id="total-text"></small></div>
</section>
<section class="quick">
  <h2>Cómo usar este lab</h2>
  <ol class="howto">
    <li><strong>Revisa tu máquina</strong><div class="code console"><div class="code-bar"><span class="dots"><i></i><i></i><i></i></span><span class="lang">terminal</span>{COPY_BTN}</div><pre><code><span class="cmd"><span class="prompt">$ </span><span class="c">bash scripts/doctor.sh</span></span></code></pre></div></li>
    <li><strong>Lee los conceptos</strong> y sigue los módulos en orden. Marca cada paso ✓ — tu avance se guarda en este navegador.</li>
    <li><strong>Verifica</strong> al final de cada ejercicio<div class="code console"><div class="code-bar"><span class="dots"><i></i><i></i><i></i></span><span class="lang">terminal</span>{COPY_BTN}</div><pre><code><span class="cmd"><span class="prompt">$ </span><span class="c">bash {home["first_check"]}</span></span></code></pre></div></li>
    <li><strong>Limpia</strong> cuando quieras empezar de cero<div class="code console"><div class="code-bar"><span class="dots"><i></i><i></i><i></i></span><span class="lang">terminal</span>{COPY_BTN}</div><pre><code><span class="cmd"><span class="prompt">$ </span><span class="c">bash scripts/cleanup.sh</span></span></code></pre></div></li>
  </ol>
</section>
{''.join(cards)}
"""
    return SHELL.format(title="Inicio", nav=nav_html("", titles), body=body, pager="", toc="", rail="", progress="",
                        src="scripts/build-docs.py", steps=json.dumps(steps), **ICON_ARGS).replace(
        '<article class="content">', '<article class="content home">')


DISENO_MD = """# Diseño del taller

> Todos los talleres comparten los componentes de `_shared/assets/style.css`; cada uno cambia solo sus colores en `[theme]` de `workshop.toml`. Esta página muestra cómo quedan. Cambia el tema (☾/☀) para ver los dos.

## Avisos

> **Objetivo:** así se ve el objetivo de un ejercicio.

> 💡 Un consejo o atajo.

> ⚠️ Algo que puede salir mal y cómo evitarlo.

> 🐳 Si vienes de Docker: en qué se parece y en qué no.

> 🔁 **Si vienes de TS o Python:** la equivalencia con lo que ya sabes de otro lenguaje o herramienta.

> 🐚 **Shell · tuberías:** explicación de bash que se pliega, para quien ya la conoce.

> Una nota sin icono.

## Código

```console
$ echo "hola, {term}"
hola, {term}
```

Usa un bloque `anatomia` la **primera vez** que aparece un comando con tres o más piezas nuevas (opciones, argumentos, subcomandos), y cuando una opción cambia por completo lo que hace el comando. En el Markdown, la primera línea es el comando y cada línea siguiente es `pieza → explicación`, en el mismo orden en que aparecen las piezas en el comando. La explicación admite Markdown en línea. Para una línea de código en lugar de un comando, `anatomia-codigo` (sin el `$`). El bloque no sustituye al `console` con la salida real: va justo después. En GitHub se lee como texto plano, así que también se entiende ahí.

```anatomia
$ ls -l --color=auto /etc
ls → el programa
-l → formato largo
--color=auto → color solo en una terminal
/etc → la carpeta que lista
```

## Texto y glosario

Un párrafo con un [enlace](../index.html), `código en línea` y un término del glosario: {term}. Pasa el puntero o pulsa sobre él.

| Columna | Otra |
|---|---|
| `valor` | texto |

## Diagramas

Los genera `scripts/gen-diagrams.py` con `_shared/diagrams.py` y van incrustados en la página, con los colores `--dg-*` del tema.

{diagram}

### Paso a paso

Cuando un diagrama cuenta un **flujo** (un paquete que cruza la red, un saludo de protocolo), se anima paso a paso:

- **Empieza en pausa.** Se avanza con ◀ ▶, con los puntos o con las flechas del teclado; ▶ Reproducir lo recorre solo, un paso cada 2,6 s, y se puede pausar.
- **Subtítulos.** La narración va en una banda oscura pegada bajo el diagrama, como en un video, con el número de paso. Mide lo que el subtítulo más largo, así que no brinca al avanzar. Cada uno tiene 110 caracteres como máximo (dos líneas); el build avisa si alguno se pasa. Con JS, además se anuncia a los lectores de pantalla.
- **Lo que cambia se resalta:** el campo con dos pulsos (nunca más de tres por segundo), y las tablas de estado (conntrack, ARP, rutas) se llenan en el paso en que cambian.
- **Con «reducir movimiento»** no hay transiciones: cada paso aparece directamente en su estado final.
- **CSS primero.** Los pasos son botones de radio y `:has()` dibuja el marcado, así que funciona sin JS. El JS solo añade anterior, siguiente, reproducir y el anuncio.
- **El estático no se pierde.** `NOMBRE.svg` sigue siendo el del README de GitHub y el de imprimir; el animado es `NOMBRE.anim.svg`, que sale de declarar los pasos con `d.anim(...)`.
"""


def diseno_html(titles, steps) -> str:
    """docs/diseno.html: los tokens con su contraste y los componentes, todo con la paleta del taller."""
    glossary = load_glossary()
    svgs = sorted(f for f in DIAG.glob("*.svg") if not f.name.endswith(".anim.svg"))
    anims = sorted(DIAG.glob("*.anim.svg"))  # si hay uno animado, la muestra es ese
    if anims: svgs = [anims[0].with_name(anims[0].name.replace(".anim.svg", ".svg"))]
    md = DISENO_MD.format(term=glossary[0]["aliases"][0],
                          diagram=f"![Un diagrama del taller](../assets/diagrams/{svgs[0].name})" if svgs else "")
    title, body, toc = render(md, MD / "diseno.md", "diseno")
    body = add_terms(body, glossary)
    light, dark = theme.palettes(THEME)
    bar = lambda r, m: (f'{r:.1f}<span class="bar ratio" style="--r:{r:.2f};--m:{m}" aria-hidden="true"><span></span></span>')
    sw = "".join(f'<li><span style="background:var(--{n})"></span><code>--{n}</code><small>{light[n]} · {dark[n]}'
                 f'{" · [theme]" if n in THEME else ""}</small></li>' for n in light if not n.startswith("band"))
    rows = "".join(f"<tr><td><code>--{f}</code> sobre <code>--{b}</code></td><td>{m}</td>"
                   f"<td>{bar(lc, m)}</td><td>{bar(dc, m)}</td></tr>" for f, b, m, lc, dc in theme.report(THEME))
    tokens = (f'<h2 id="paleta">Paleta</h2><ul class="swatches">{sw}</ul>'
              f'<h2 id="contraste">Contraste</h2><p>El build se detiene si un par no llega al mínimo (WCAG: 4.5 texto, 3 bordes). <code>--band</code> y <code>--band-2</code> son el punto más intenso de la banda oscura: <code>--code-bg</code> con un 50 % de <code>--accent</code> o <code>--accent-2</code>.</p>'
              f'<div class="table-wrap"><table><thead><tr><th>Par</th><th>Mínimo</th><th>Claro</th><th>Oscuro</th></tr>'
              f'</thead><tbody>{rows}</tbody></table></div>')
    card = (f'<h2 id="tarjetas">Tarjetas y progreso</h2><div class="cards"><a class="card" href="index.html">'
            f'<span class="card-icon">{icon(CFG["icon"])}</span><span class="card-num">01</span><strong>Una tarjeta</strong>'
            f'<span class="card-desc">Así se ve un ejercicio en la portada.</span><span class="card-meta">5 pasos</span>'
            f'<span class="bar"><span style="width:60%"></span></span></a></div>')
    # la misma pieza en claro a 360 px y en oscuro: cada marco fija su color-scheme y los tokens light-dark() lo siguen
    callouts = "".join(m.group(0) for k in ("goal", "warn") if (m := re.search(rf'<aside class="callout {k}">.*?</aside>', body, re.S)))
    card += ('<p>La misma pieza en claro a 360 px (móvil) y en oscuro a ancho libre, sin importar el tema de la página: cada marco fija su '
             '<code>color-scheme</code> y los colores, hechos con <code>light-dark()</code>, lo siguen.</p><div class="frames">'
             + "".join(f'<figure class="frame {c}"><figcaption>{c} · {w}</figcaption>{card[card.index("<div class="):]}{callouts}</figure>'
                       for c, w in (("claro", "360 px"), ("oscuro", "ancho libre"))) + "</div>")
    body = body.replace('<h2 id="avisos"', tokens + card + '<h2 id="avisos"', 1)
    toc = [("paleta", "Paleta"), ("contraste", "Contraste"), ("tarjetas", "Tarjetas y progreso"), *toc]
    return page("diseno", title, body, toc, titles, steps, src="workshop.toml [theme] · _shared/assets/style.css")


def copy_assets() -> None:
    """Los docs/ de cada taller llevan su copia de los assets comunes: así funcionan sueltos y con file://."""
    dest = DOCS / "assets"
    dest.mkdir(parents=True, exist_ok=True)
    (dest / "fonts").mkdir(exist_ok=True)
    fonts = [f"fonts/{p.name}" for p in (SHARED / "assets" / "fonts").iterdir()]
    for f in ("style.css", "app.js", *fonts):
        src = SHARED / "assets" / f
        if not (dest / f).exists() or (dest / f).read_bytes() != src.read_bytes():
            shutil.copyfile(src, dest / f)


def main() -> None:
    theme.check(THEME)
    copy_assets()
    titles, steps, descs, rendered = {}, {}, {}, {}
    glossary = load_glossary()
    for slug in ORDER:
        src = source_for(slug)
        md = src.read_text()
        title, body, toc = render(md, src, slug)
        if slug not in ("glosario", "cheatsheet"):
            body = add_terms(body, glossary)
        titles[slug] = title
        steps[slug] = len(re.findall(r"^### Paso ", md, flags=re.M))
        m = re.search(r"^> \*\*Objetivo:\*\* (.+)$", md, flags=re.M) or re.search(r"^> (.+)$", md, flags=re.M)
        d = re.sub(r"[`*]", "", m.group(1)) if m else ""
        descs[slug] = d[:1].upper() + d[1:]
        rendered[slug] = (title, body, toc)
    for slug, (title, body, toc) in rendered.items():
        (DOCS / f"{slug}.html").write_text(page(slug, title, body, toc, titles, steps))
    (DOCS / "index.html").write_text(index_html(titles, steps, descs))
    (DOCS / "diseno.html").write_text(diseno_html(titles, steps))
    print(f"✔ {len(rendered) + 2} páginas generadas en {DOCS.relative_to(ROOT)}/")


if __name__ == "__main__":
    main()
