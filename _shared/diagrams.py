"""Mini-librería de diagramas SVG para los talleres (cajas, textos y flechas con clases CSS).

Cada taller tiene su scripts/gen-diagrams.py, que hace `from diagrams import *` y dibuja:
    d = D("nombre", 760, 300, "título accesible"); d.box(...); d.arrow(...); d.save()
Flechas: kind="n" (neutra), "p" (color del taller; también purple=True), "ok" (permitido, verde)
y "no" (bloqueado: roja, discontinua y con el ícono ban, para no depender solo del color).
Íconos de Lucide (_shared/lucide.json): d.icon(x, y, "server") o box(..., icon="server").
Uso: python3 scripts/gen-diagrams.py docs/assets/diagrams   (la carpeta de salida es el argumento)

Diagramas animados paso a paso (opcional): box(..., key="router") marca un equipo, `with d.static():`
envuelve lo que solo va en la versión estática y d.anim(...) declara los pasos. save() escribe entonces,
además de NOMBRE.svg (estático: README de GitHub e impresión), NOMBRE.anim.svg con los pasos en
data-steps; build-docs lo pone en la guía con sus controles. El movimiento lo hace CSS (:has + radios).
"""
import sys, os, html, json
from contextlib import contextmanager
from icons import LUCIDE

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
STYLE = """<style>
.d-bg{fill:var(--dg-bg,#f8fafc)}
.d-box{fill:var(--dg-box,#ffffff);stroke:var(--dg-line,#94a3b8);stroke-width:1.5}
.d-p{fill:var(--dg-p-fill,#ede9fe);stroke:var(--dg-p,#7c3aed);stroke-width:1.5}
.d-t{fill:var(--dg-t-fill,#ccfbf1);stroke:var(--dg-t,#0d9488);stroke-width:1.5}
.d-a{fill:var(--dg-a-fill,#fef3c7);stroke:var(--dg-a,#d97706);stroke-width:1.5}
.d-r{fill:var(--dg-r-fill,#fee2e2);stroke:var(--dg-r,#dc2626);stroke-width:1.5}
.d-zone{fill:none;stroke:var(--dg-line,#94a3b8);stroke-width:1.5;stroke-dasharray:6 4}
.d-zp{fill:none;stroke:var(--dg-p,#7c3aed);stroke-width:2;stroke-dasharray:7 4}
.d-txt{fill:var(--dg-text,#0f172a);font:600 14px 'Atkinson Hyperlegible Next',system-ui,-apple-system,'Segoe UI',sans-serif}
.d-sm{fill:var(--dg-text,#0f172a);font:400 12px 'Atkinson Hyperlegible Next',system-ui,-apple-system,'Segoe UI',sans-serif}
.d-mono{fill:var(--dg-text,#0f172a);font:500 12px ui-monospace,'JetBrains Mono',Menlo,monospace}
.d-mut{fill:var(--dg-muted,#64748b);font:400 12px 'Atkinson Hyperlegible Next',system-ui,-apple-system,'Segoe UI',sans-serif}
.d-ttl{fill:var(--dg-muted,#64748b);font:700 11px 'Atkinson Hyperlegible Next',system-ui,sans-serif;letter-spacing:.08em;text-transform:uppercase}
.d-arr{stroke:var(--dg-arrow,#475569);stroke-width:1.8;fill:none}
.d-arrp{stroke:var(--dg-p,#7c3aed);stroke-width:2;fill:none}
.d-head{fill:var(--dg-arrow,#475569)}
.d-headp{fill:var(--dg-p,#7c3aed)}
.d-arrok{stroke:var(--dg-ok,#15803d);stroke-width:2;fill:none}
.d-arrno{stroke:var(--dg-r,#dc2626);stroke-width:2;fill:none;stroke-dasharray:6 4}
.d-headok{fill:var(--dg-ok,#15803d)}
.d-headno{fill:var(--dg-r,#dc2626)}
.d-ico{fill:none;stroke:var(--dg-text,#0f172a);stroke-width:2;stroke-linecap:round;stroke-linejoin:round}
.d-ico-ok{stroke:var(--dg-ok,#15803d)}
.d-ico-no{stroke:var(--dg-r,#dc2626)}
</style>"""

def esc(s): return html.escape(str(s))

class D:
    def __init__(s, name, w, h, title):
        s.name, s.w, s.h, s.title, s.el = name, w, h, title, []
        s.steps = None
    def rect(s, x, y, w, h, cls="d-box", r=10):
        s.el.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" class="{cls}"/>')
    def text(s, x, y, t, cls="d-txt", anchor="middle"):
        s.el.append(f'<text x="{x}" y="{y}" class="{cls}" text-anchor="{anchor}">{esc(t)}</text>')
    def icon(s, x, y, name, size=20, cls=""):
        s.el.append(f'<svg x="{x}" y="{y}" width="{size}" height="{size}" viewBox="0 0 24 24" class="d-ico {cls}" aria-hidden="true">{LUCIDE[name]}</svg>')
    def box(s, x, y, w, h, title, sub=None, cls="d-box", sub2=None, mono=False, icon=None, key=None):
        s.rect(x, y, w, h, cls + (f" n-{key}" if key else ""))
        if icon: s.icon(x + 10, y + 10, icon, 18)
        cy = y + h/2 + 5 - (8 if sub else 0) - (7 if sub2 else 0)
        s.text(x+w/2, cy, title)
        if sub: s.text(x+w/2, cy+18, sub, "d-mono" if mono else "d-mut")
        if sub2: s.text(x+w/2, cy+34, sub2, "d-mut")
    def arrow(s, x1, y1, x2, y2, label=None, purple=False, lx=None, ly=None, mono=True, both=False, path=None, kind=None):
        mid = kind or ("p" if purple else "n")
        cls = {"n": "d-arr", "p": "d-arrp", "ok": "d-arrok", "no": "d-arrno"}[mid]
        if mid == "no" and not path:  # el ícono ban en el centro de la flecha bloqueada
            s.icon((x1+x2)/2 - 10, (y1+y2)/2 - 10, "ban", 20, "d-ico-no")
        if path:
            s.el.append(f'<path d="{path}" class="{cls}" marker-end="url(#h{mid}-{s.name})"/>')
        else:
            extra = f' marker-start="url(#t{mid}-{s.name})"' if both else ""
            s.el.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" class="{cls}" marker-end="url(#h{mid}-{s.name})"{extra}/>')
        if label:
            lx = lx if lx is not None else (x1+x2)/2
            ly = ly if ly is not None else (y1+y2)/2 - (18 if mid == "no" else 8)
            s.text(lx, ly, label, "d-mono" if mono else "d-mut")
    @contextmanager
    def static(s):
        """Lo dibujado dentro solo sale en el SVG estático (en el animado lo cuentan los pasos)."""
        start = len(s.el)
        yield
        s.el[start:] = ['<g class="d-static">' + "".join(s.el[start:]) + "</g>"]

    def anim(s, nodes, steps, lane=178, pw=212, table=None, h=None, fields=(("origen", "src"), ("destino", "dst"))):
        """Paso a paso: un paquete con sus campos (por defecto origen y destino) va de un equipo a otro.
        nodes: {"pc1": x_centro, ...}; un equipo puede ser (x_centro, y) si comparte x con otro: el paquete va a esa altura y no a `lane`.
        steps: [dict(at, src, dst, cap, back=0, drop=0, lit="otro_equipo", chg="src dst", rows=n, hit=k)].
        fields: (etiqueta, clave) de cada línea del paquete, p. ej. ("flags", "flg"); cada paso da el valor de cada clave
        y `chg` las que cambian (separadas por espacios). El paquete mide 12 + 20 px por campo.
        table: dict(x, y, w, title, rows=[texto, ...], dy=18); el paso muestra las `rows` primeras filas y resalta `hit`.
        h: alto del SVG animado, si el carril o la tabla no caben en el del estático."""
        s.pos = lambda at: nodes[at] if isinstance(nodes[at], tuple) else (nodes[at], lane)
        s.steps = dict(nodes=nodes, steps=steps, lane=lane, pw=pw, table=table, h=h or s.h, fields=fields)

    def _anim_svg(s, defs):
        a, n = s.steps, s.name
        sel = lambda i: f'.dg-{n}:has(.dg-steps input[value="{i}"]:checked)'
        over, css = [], []
        t = a["table"]
        if t:
            dy = t.get("dy", 18)
            rows = "".join(f'<rect x="{t["x"]+8}" y="{t["y"]+30+k*dy}" width="{t["w"]-16}" height="20" rx="4" class="d-a dg-hl h{k}"/>'
                           f'<text x="{t["x"]+16}" y="{t["y"]+44+k*dy}" class="d-mono dg-row r{k}">{esc(r)}</text>' for k, r in enumerate(t["rows"]))
            h = 32 + dy * len(t["rows"]) + max(0, 24 - dy)  # margen bajo la última fila resaltada (alta 20)
            over.append(f'<g class="dg-tbl"><rect x="{t["x"]}" y="{t["y"]}" width="{t["w"]}" height="{h}" rx="10" class="d-p"/>'
                        f'<text x="{t["x"]+16}" y="{t["y"]+22}" class="d-ttl" text-anchor="start">{esc(t["title"])}</text>{rows}</g>')
        pw, variants, ph = a["pw"], [], 12 + 20 * len(a["fields"])
        dentro = lambda x: min(max(x - pw/2, 8), s.w - pw - 8)   # centrado en el equipo, sin salirse del dibujo
        for i, st in enumerate(a["steps"], 1):
            lines = []
            for k, (lbl, key) in enumerate(a["fields"]):
                y = 23 + 20 * k
                if key in st.get("chg", "").split():
                    lines.append(f'<rect x="10" y="{y-14}" width="{pw-18}" height="19" rx="4" class="d-a dg-chg"/>')
                lines.append(f'<text x="16" y="{y}" class="d-mono"><tspan class="d-mut">{lbl:<8}</tspan>{esc(st[key])}</text>')
            variants.append(f'<g class="dg-v s{i}">{"".join(lines)}</g>')
            x, y = s.pos(st["at"])
            css.append(f'{sel(i)} .dg-pkt{{translate:{dentro(x):g}px {y}px}}')
            css.append(f'{sel(i)} .dg-v.s{i}{{display:inline}}')
            css.append(f'{sel(i)} .n-{st["at"]}{{stroke-width:3.5}}')
            if st.get("lit"): css.append(f'{sel(i)} .n-{st["lit"]}{{stroke-width:3.5}}')
            if st.get("back"): css.append(f'{sel(i)} .dg-pkt{{--pk:var(--dg-ok,#15803d)}}')
            if st.get("drop"): css.append(f'{sel(i)} .dg-pkt{{--pk:var(--dg-r,#dc2626)}}')
            if t and st.get("rows"):
                css.append(f'{sel(i)} .dg-tbl{{opacity:1}}')
                css.append(f'{sel(i)} :is({",".join(f".r{k}" for k in range(st["rows"]))}){{opacity:1}}')
            if t and "hit" in st: css.append(f'{sel(i)} .dg-tbl :is(.r{st["hit"]},.h{st["hit"]}){{opacity:1;font-weight:800}}')
        x0, y0 = s.pos(a["steps"][0]["at"])
        css.insert(0, f'.dg-{n} .dg-pkt{{translate:{dentro(x0):g}px {y0}px}}')  # posición base (paso 1)
        over.append(f'<g class="dg-pkt"><rect width="{pw}" height="{ph}" rx="9" class="dg-pkt-box"/>'
                    f'<rect width="6" height="{ph}" rx="3" class="dg-pkt-stripe"/>{"".join(variants)}</g>')
        data = esc(json.dumps([st["cap"] for st in a["steps"]], ensure_ascii=False))
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {s.w} {a["h"]}" role="img" aria-labelledby="ta-{n}" class="diagram" data-steps="{data}">'
                f'<title id="ta-{n}">{esc(s.title)}</title>{STYLE}<style>{"".join(css)}</style><defs>{defs}</defs>'
                f'<rect width="{s.w}" height="{a["h"]}" rx="14" class="d-bg"/>' + "".join(s.el) + "".join(over) + '</svg>\n')

    def save(s):
        defs = []
        for mid, hc in (("n", "d-head"), ("p", "d-headp"), ("ok", "d-headok"), ("no", "d-headno")):
            defs.append(f'<marker id="h{mid}-{s.name}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" class="{hc}"/></marker>')
            defs.append(f'<marker id="t{mid}-{s.name}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" class="{hc}"/></marker>')
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {s.w} {s.h}" role="img" aria-labelledby="t-{s.name}" class="diagram">'
               f'<title id="t-{s.name}">{esc(s.title)}</title>{STYLE}<defs>{"".join(defs)}</defs>'
               f'<rect width="{s.w}" height="{s.h}" rx="14" class="d-bg"/>' + "".join(s.el) + '</svg>\n')
        open(os.path.join(OUT, s.name + ".svg"), "w").write(svg)
        if s.steps:
            open(os.path.join(OUT, s.name + ".anim.svg"), "w").write(s._anim_svg("".join(defs)))
        if getattr(s, "run", None):   # sesión paso a paso: el mismo dibujo, con las reglas de cada paso y los subtítulos
            data = esc(json.dumps(s.run["caps"], ensure_ascii=False))
            open(os.path.join(OUT, s.name + ".anim.svg"), "w").write(
                svg.replace(' class="diagram">', f' class="diagram" data-steps="{data}">', 1).replace("</defs>", f'</defs><style>{s.run["css"]}</style>', 1))


# ── Sesión del agente: una curva de inicio a meta con cada acción (estilo «run» del artículo de Anthropic) ──
# leer_sesion() saca los eventos de `claude -p --output-format stream-json --verbose`; D.sesion() los dibuja.
# Todo es CSS dentro del SVG: la curva se dibuja sola y cada ficha aparece cuando la curva llega a ella.
# Con prefers-reduced-motion se ve completo y quieto; al pasar el ratón, se pausa.

def leer_sesion(path):
    """Eventos [{tool, arg, kind}] de un stream-json. kind: ok, no (denegado), err (falló), back (hook Stop).
    A mano se pueden poner además: human (la persona aprueba), human-no (la persona deniega) y auto (el clasificador aprueba)."""
    ev, por_id, cwd = [], {}, ""
    for linea in open(path):
        m = json.loads(linea)
        if m.get("type") == "system" and m.get("subtype") == "init": cwd = m.get("cwd", "")
        msg = m.get("message"); cont = msg.get("content") if isinstance(msg, dict) else None
        if not isinstance(cont, list): continue
        for c in cont:
            if c.get("type") == "tool_use" and c["name"] != "ToolSearch":   # ToolSearch: carga herramientas, no actúa
                a = c["input"].get("file_path") or c["input"].get("command") or c["input"].get("pattern") or ""
                a = os.path.basename(a) if c["input"].get("file_path") else a.split("\n")[0]
                por_id[c["id"]] = e = dict(tool=c["name"], arg=a if len(a) <= 26 else a[:25] + "…", kind="ok")
                ev.append(e)
            elif c.get("type") == "tool_result" and c.get("is_error") and c.get("tool_use_id") in por_id:
                txt = json.dumps(c.get("content"))
                por_id[c["tool_use_id"]]["kind"] = "no" if "denied" in txt or "permission" in txt else "err"
            elif c.get("type") == "text" and m["type"] == "user" and c["text"].startswith("Stop hook feedback"):
                ev.append(dict(tool="Stop", arg="", kind="back"))
    return ev

def _bez(p0, p1, p2, p3, n=24):
    return [tuple((1-t)**3*a + 3*(1-t)**2*t*b + 3*(1-t)*t**2*c + t**3*d for a, b, c, d in zip(p0, p1, p2, p3))
            for t in (i/n for i in range(n+1))]

def _sesion(s, eventos, caps, meta="ok", cy=None):
    """Dibuja la sesión. eventos: de leer_sesion() o a mano, con `by` opcional (quién decidió: «deny: Edit(/tests/**)»).
    caps: subtítulos, uno para el inicio (el encargo), uno por evento y uno para la meta (len(eventos) + 2).
    meta: ok (terminó en verde) o aviso (terminó, pero con algo en rojo).
    save() escribe NOMBRE.svg (la sesión entera) y NOMBRE.anim.svg (paso a paso, con los controles de build-docs)."""
    assert len(caps) == len(eventos) + 2, f"{s.name}: hacen falta {len(eventos) + 2} subtítulos (inicio, uno por evento y meta)"
    r = f"run-{s.name}"
    x0, x1 = 28, s.w - 44
    dx = (x1 - x0) / (len(eventos) + 1)
    sube = {"ok": -1, "auto": -1, "human": 1, "no": 1, "err": 1, "back": 1, "human-no": 1}
    # Reparto: cada ficha, en la primera altura libre de su lado; el alto del SVG sale de lo que ocupen.
    fichas = []
    for i, e in enumerate(eventos):
        x, lado = x0 + dx*(i+1), sube[e["kind"]]
        w = max(len(f'{e["tool"]} {e["arg"]}'.strip()) * 7.3, len(e.get("by", "")) * 6.3) + 40
        h = 46 if e.get("by") else 30
        bx = min(max(x - 14, 12), s.w - w - 12)
        lvl = 0
        while any(f["lado"] == lado and f["lvl"] == lvl and bx < f["bx"] + f["w"] + 8 and f["bx"] < bx + w + 8 for f in fichas): lvl += 1
        fichas.append(dict(x=x, lado=lado, w=w, h=h, bx=bx, lvl=lvl, dist=38 + 22 + lvl*54))
    arriba = max([f["dist"] + f["h"] for f in fichas if f["lado"] < 0] + [38])
    abajo = max([f["dist"] + f["h"] for f in fichas if f["lado"] > 0] + [38])
    cy = cy or arriba + 16
    s.h = cy + abajo + 16
    pts = [(x0, cy)] + [(x0 + dx*(i+1), cy + 38*sube[e["kind"]]) for i, e in enumerate(eventos)] + [(x1, cy)]
    d, curva = f"M{x0},{cy}", [pts[0]]
    for (ax, ay), (bx, by_) in zip(pts, pts[1:]):
        c1, c2 = (ax + dx/2, ay), (bx - dx/2, by_)
        d += f" C{c1[0]:.1f},{c1[1]:.1f} {c2[0]:.1f},{c2[1]:.1f} {bx:.1f},{by_:.1f}"
        curva += _bez((ax, ay), c1, c2, (bx, by_))[1:]
    largos = [0.0]
    for (ax, ay), (bx, by_) in zip(curva, curva[1:]): largos.append(largos[-1] + ((bx-ax)**2 + (by_-ay)**2) ** .5)
    frac = lambda x: largos[min(range(len(curva)), key=lambda i: abs(curva[i][0] - x))] / largos[-1]
    s.el.append(f'<g class="{r}"><line x1="{x0}" y1="{cy}" x2="{x1}" y2="{cy}" class="d-zone"/>')
    s.el.append(f'<path d="{d}" pathLength="1" class="{r}-c" fill="none" stroke="var(--dg-p,#7c3aed)" stroke-width="2.5" stroke-linecap="round"/>')
    s.el.append(f'<rect x="{x0-6}" y="{cy-6}" width="12" height="12" rx="3" class="d-box"/>')
    estilo = {"ok": ("d-box", "check", "d-ico-ok"), "no": ("d-r", "ban", "d-ico-no"), "err": ("d-r", "triangle-exclamation-point", "d-ico-no"),
              "back": ("d-a", "refresh-cw", ""), "human": ("d-p", "user", ""), "human-no": ("d-r", "user", "d-ico-no"),
              "auto": ("d-box", "shield", "d-ico-ok")}
    cajas, tallos = [], []
    pos = len(s.el)
    for i, (e, (x, y), f) in enumerate(zip(eventos, pts[1:-1], fichas)):
        lado, w, h, bx = f["lado"], f["w"], f["h"], f["bx"]
        cls, ico, icls = estilo[e["kind"]]
        by_ = cy - f["dist"] - h if lado < 0 else cy + f["dist"]
        cajas.append((bx, by_, w, h))
        k = f"{r}-k{i}"
        tallos.append(f'<g class="{k}"><line x1="{x}" y1="{y}" x2="{x}" y2="{by_ + (h if lado < 0 else 0)}" class="d-arr" stroke-dasharray="2 3"/>'
                      f'<rect x="{x-4}" y="{y-4}" width="8" height="8" rx="2" fill="var(--dg-p,#7c3aed)"/></g>')
        s.el.append(f'<g class="{k}">')
        s.rect(bx, by_, w, h, cls + f" {k}-box", 8)
        s.icon(bx + 8, by_ + 7, ico, 16, icls)
        s.el.append(f'<text x="{bx+30}" y="{by_+20}" class="d-mono"><tspan font-weight="700">{esc(e["tool"])}</tspan> {esc(e["arg"])}</text>')
        if e.get("by"): s.text(bx + 30, by_ + 37, e["by"], "d-mut", "start")
        s.el.append('</g>')
    s.el[pos:pos] = tallos   # las líneas, debajo de todas las fichas
    mcls, mico, micls = ("d-t", "check", "d-ico-ok") if meta == "ok" else ("d-a", "triangle-exclamation-point", "")
    s.el.append(f'<rect x="{x1}" y="{cy-15}" width="30" height="30" rx="7" class="d-box"/><g class="{r}-meta">')
    s.rect(x1, cy - 15, 30, 30, mcls, 7); s.icon(x1 + 5, cy - 10, mico, 20, micls)
    s.el.append('</g></g>')
    for i, a in enumerate(cajas):   # avisa si dos fichas se tapan o una se sale
        if a[1] < 0 or a[1] + a[3] > s.h: print(f"⚠ {s.name}: la ficha {i+1} se sale por arriba o por abajo (sube h)")
        for j, b in enumerate(cajas[:i]):
            if a[0] < b[0]+b[2] and b[0] < a[0]+a[2] and a[1] < b[1]+b[3] and b[1] < a[1]+a[3]:
                print(f"⚠ {s.name}: las fichas {j+1} y {i+1} se tapan (acorta el texto o ensancha el diagrama)")
    # Paso a paso: paso 1 = el encargo (nada dibujado); paso i+2 = la curva llega a la ficha i; el último, a la meta.
    sel = lambda i: f'.dg-{s.name}:has(.dg-steps input[value="{i}"]:checked)'
    n = len(eventos)
    css = [f".dg-{s.name} .{r}-c{{stroke-dasharray:1;stroke-dashoffset:1}}",
           f".dg-{s.name} :is({','.join(f'.{r}-k{i}' for i in range(n))},.{r}-meta){{opacity:0}}",
           f"@media (prefers-reduced-motion:no-preference){{.dg-{s.name} .{r}-c{{transition:stroke-dashoffset .9s ease-in-out}}"
           f".dg-{s.name} [class*='{r}-'] {{transition:opacity .4s .5s}}}}"]
    for i in range(n + 1):
        hasta = frac(pts[i+1][0]) if i < n else 1
        css.append(f"{sel(i+2)} .{r}-c{{stroke-dashoffset:{1-hasta:.4f}}}")
        css.append(f"{sel(i+2)} :is({','.join(f'.{r}-k{j}' for j in range(min(i+1, n)))}{f',.{r}-meta' if i == n else ''}){{opacity:1}}")
        if i < n: css.append(f"{sel(i+2)} .{r}-k{i}-box{{stroke-width:3.5}}")
    s.run = dict(css="".join(css), caps=caps)
    narr = [f'{i+1}. {e["tool"]} {e["arg"]}: ' + {"ok": "pasa", "no": "bloqueada", "err": "falla", "back": "el hook lo manda de vuelta", "human": "la persona la aprueba",
               "human-no": "la persona la deniega", "auto": "el clasificador la aprueba"}[e["kind"]]
            + (f' ({e["by"]})' if e.get("by") else "") for i, e in enumerate(eventos)]
    s.title += ". " + ". ".join(narr) + (". Llega a la meta." if meta == "ok" else ". Termina, con un aviso.")

D.sesion = _sesion
