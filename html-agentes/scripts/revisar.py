#!/usr/bin/env python3
"""Revisa un HTML que entregó el agente: lo común a todo el taller y las marcas de cada pedido.

Uso:
  revisar.py comun ARCHIVO
  revisar.py enfoques ARCHIVO --repo R
  revisar.py plan ARCHIVO --repo R
  revisar.py revision ARCHIVO --repo R --base main --rama podio
  revisar.py explicacion ARCHIVO --repo R --base main --rama podio
  revisar.py mapa ARCHIVO --repo R
  revisar.py diagrama ARCHIVO --repo R
  revisar.py figuras ARCHIVO
  revisar.py animacion ARCHIVO
  revisar.py prototipo ARCHIVO --repo R

Las marcas (data-enfoque, data-criterio, data-severidad…) se le piden al agente en el prompt:
así una máquina comprueba lo que un humano tardaría en revisar a ojo.
Sale con 1 si algo falla. Solo biblioteca estándar.
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import tempfile
import sys
from html.parser import HTMLParser
from pathlib import Path

fallos = 0


def ok(cond: bool, msg: str, detalle: str = "") -> bool:
    global fallos
    print(("  ✔ " if cond else "  ✘ ") + msg + ("" if cond or not detalle else f"\n      {detalle}"))
    fallos += not cond
    return cond


class Arbol(HTMLParser):
    """Guarda cada elemento con sus atributos, su texto y su padre (lo justo para estas revisiones)."""

    VACIOS = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr"}

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.elementos: list[dict] = []
        self.pila: list[dict] = []
        self.codigo: list[str] = []  # texto dentro de <code>
        self.estilos: list[str] = []
        self._en_style = False

    def handle_starttag(self, tag, attrs):
        e = {"tag": tag, "a": dict(attrs), "texto": [], "padre": self.pila[-1] if self.pila else None}
        self.elementos.append(e)
        self._en_style = tag == "style"
        if tag not in self.VACIOS:
            self.pila.append(e)

    def handle_endtag(self, tag):
        self._en_style = False
        for i in range(len(self.pila) - 1, -1, -1):
            if self.pila[i]["tag"] == tag:
                del self.pila[i:]
                break

    def handle_data(self, data):
        if self._en_style:
            self.estilos.append(data)
        for e in self.pila:
            e["texto"].append(data)
        if any(e["tag"] == "code" for e in self.pila):
            self.codigo.append(data)

    def con(self, attr: str) -> list[dict]:
        return [e for e in self.elementos if attr in e["a"]]


def dentro(e: dict, otro: dict) -> bool:
    p = e["padre"]
    while p is not None:
        if p is otro:
            return True
        p = p["padre"]
    return False


def leer(archivo: str) -> tuple[str, Arbol]:
    html = Path(archivo).read_text(encoding="utf-8")
    a = Arbol()
    a.feed(html)
    return html, a


def comun(archivo: str) -> Arbol:
    print(f"Lo común ({archivo})")
    html, a = leer(archivo)
    externos = [v for e in a.elementos for k, v in e["a"].items()
                if k in ("src", "href") and v and re.match(r"(https?:)?//", v) and e["tag"] != "a"]
    externos += re.findall(r"""(?:@import|url\()\s*['"]?((?:https?:)?//[^'")\s]+)""", html)
    ok(not externos, "abre sin red: ningún recurso externo", "externos: " + ", ".join(externos[:3]))
    ok("prefers-color-scheme" in html, "tiene modo oscuro (prefers-color-scheme)")
    css = "\n".join(a.estilos) + "\n" + "\n".join(e["a"].get("style") or "" for e in a.elementos)
    chicos = sorted({float(n) for n in re.findall(r"font-size\s*:\s*(\d+(?:\.\d+)?)px", css) if float(n) < 11})
    ok(not chicos, "ningún texto de menos de 11 px", f"tamaños: {chicos}")
    ok(len(html) < 600_000, f"pesa {len(html) // 1024} KB (menos de 600 KB)")
    return a


def citas_con_linea(a: Arbol, repo: Path, ref: str) -> None:
    """Cada «archivo:línea» citado en el código debe existir en el repo, con esa línea."""
    citas = set(re.findall(r"\b([\w./-]+\.(?:ts|js|html|json|md|py|txt)):(\d+)", " ".join(a.codigo)))
    todos = subprocess.run(["git", "-C", str(repo), "ls-tree", "-r", "--name-only", ref], capture_output=True, text=True).stdout.split()
    malas = []
    for ruta, n in citas:
        # «motor.ts:61» sin carpeta vale si hay un solo archivo con ese nombre, como lo resolvería quien lee
        unico = [t for t in todos if t.endswith("/" + ruta)]
        if ruta not in todos and len(unico) == 1:
            ruta = unico[0]
        r = subprocess.run(["git", "-C", str(repo), "show", f"{ref}:{ruta}"], capture_output=True, text=True)
        if r.returncode or int(n) > len(r.stdout.splitlines()) or int(n) < 1:
            malas.append(f"{ruta}:{n}")
    ok(not malas, f"las {len(citas)} citas archivo:línea existen en el repo", "no existen: " + ", ".join(sorted(malas)[:5]))


def enfoques(archivo: str, repo: Path) -> None:
    a = comun(archivo)
    print("Enfoques")
    cols = a.con("data-enfoque")
    ok(2 <= len(cols) <= 4, f"{len(cols)} enfoques marcados con data-enfoque (de 2 a 4)")
    criterios = [frozenset(c["a"]["data-criterio"] for c in a.con("data-criterio") if dentro(c, col)) for col in cols]
    iguales = bool(criterios) and all(c == criterios[0] for c in criterios) and len(criterios[0]) >= 3
    ok(iguales, "cada enfoque tiene los mismos criterios (data-criterio, 3 o más): se pueden comparar",
       " | ".join(f"{col['a']['data-enfoque']}: {sorted(c)}" for col, c in zip(cols, criterios)))
    rec = [c for c in cols if "data-recomendado" in c["a"]]
    ok(len(rec) == 1, "uno solo lleva data-recomendado")
    citas_con_linea(a, repo, "HEAD")


def plan(archivo: str, repo: Path) -> None:
    a = comun(archivo)
    print("Plan")
    hitos = a.con("data-hito")
    ok(len(hitos) >= 3, f"{len(hitos)} hitos marcados con data-hito (3 o más)")
    sin_prueba = [h["a"]["data-hito"] for h in hitos if not "".join(h["texto"]).strip() or
                  not any(dentro(v, h) for v in a.con("data-verifica"))]
    ok(hitos and not sin_prueba, "cada hito dice cómo se verifica (data-verifica dentro)", f"sin verificación: {sin_prueba}")
    ok(len(a.con("data-riesgo")) >= 2, "al menos 2 riesgos marcados con data-riesgo")
    citas_con_linea(a, repo, "HEAD")


def cambios(repo: Path, base: str, rama: str) -> dict[str, set[int]]:
    """Líneas añadidas o cambiadas en la rama (numeración del lado nuevo), por archivo."""
    diff = subprocess.run(["git", "-C", str(repo), "diff", "-U0", f"{base}...{rama}"],
                          capture_output=True, text=True, check=True).stdout
    out: dict[str, set[int]] = {}
    actual = None
    for l in diff.splitlines():
        if l.startswith("+++ "):
            actual = l[6:] if l.startswith("+++ b/") else None
            if actual:
                out.setdefault(actual, set())
        elif l.startswith("@@") and actual:
            m = re.search(r"\+(\d+)(?:,(\d+))?", l)
            ini, n = int(m[1]), int(m[2] or 1)
            out[actual] |= set(range(ini, ini + max(n, 1)))
    return out


def revision(archivo: str, repo: Path, base: str, rama: str) -> None:
    a = comun(archivo)
    print("Revisión")
    cam = cambios(repo, base, rama)
    notas = a.con("data-severidad")
    ok(len(notas) >= 2, f"{len(notas)} notas marcadas con data-severidad")
    sev = {"bloquea", "ojo", "detalle"}
    malas = [n["a"]["data-severidad"] for n in notas if n["a"]["data-severidad"] not in sev]
    ok(notas and not malas, "cada severidad es bloquea, ojo o detalle", f"otras: {malas}")
    fuera = []
    for n in notas:
        f, l = n["a"].get("data-archivo", ""), n["a"].get("data-linea", "")
        if f not in cam or not l.isdigit() or not any(abs(int(l) - x) <= 3 for x in cam[f]):
            fuera.append(f"{f}:{l}")
    ok(notas and not fuera, "cada nota apunta a una línea que el PR cambia (data-archivo y data-linea, ±3)",
       "fuera del diff: " + ", ".join(fuera[:5]))


def explicacion(archivo: str, repo: Path, base: str, rama: str) -> None:
    a = comun(archivo)
    print("Explicación del PR")
    cam = cambios(repo, base, rama)
    pasos = a.con("data-orden")
    tratados = {p["a"].get("data-archivo") for p in pasos}
    falta = sorted(set(cam) - tratados)
    ok(not falta, f"recorre los {len(cam)} archivos del diff (data-orden con data-archivo)", f"faltan: {falta}")
    orden = [p["a"]["data-orden"] for p in pasos]
    ok(all(o.isdigit() for o in orden) and len(set(orden)) == len(orden), "el orden de lectura es 1, 2, 3… sin repetir")
    ok(bool(a.con("data-fijate")), "dice dónde fijarse (data-fijate)")


def lineas_de(repo: Path, ruta: str, ref: str = "HEAD") -> int | None:
    r = subprocess.run(["git", "-C", str(repo), "show", f"{ref}:{ruta}"], capture_output=True, text=True)
    return None if r.returncode else len(r.stdout.splitlines())


def mapa(archivo: str, repo: Path) -> None:
    """Mapa de un módulo (03): cajas con su archivo, camino principal y un recorrido en orden con rangos que existen."""
    a = comun(archivo)
    print("Mapa")
    cajas = a.con("data-caja")
    ok(len(cajas) >= 3, f"{len(cajas)} cajas en el diagrama (data-caja, 3 o más)")
    ok(bool(a.con("data-camino")), "el camino principal está marcado (data-camino)")
    pasos = a.con("data-paso")
    orden = [p["a"]["data-paso"] for p in pasos]
    ok(len(pasos) >= 4, f"{len(pasos)} pasos en el recorrido (data-paso, 4 o más)")
    ok(orden == [str(i) for i in range(1, len(orden) + 1)], "los pasos van 1, 2, 3… en orden", f"orden: {orden}")
    malos = []
    for p in pasos:
        ruta, rango = p["a"].get("data-archivo", ""), p["a"].get("data-lineas", "")
        m = re.fullmatch(r"(\d+)(?:-(\d+))?", rango.replace("–", "-"))
        n = lineas_de(repo, ruta)
        if n is None or not m or not 1 <= int(m[1]) <= int(m[2] or m[1]) <= n:
            malos.append(f"{ruta}:{rango}")
    ok(pasos and not malos, "cada paso cita un archivo y unas líneas que existen en main (data-archivo, data-lineas)",
       "no existen: " + ", ".join(malos[:5]))
    archivos_cajas = {c["a"].get("data-archivo") for c in cajas}
    sin_caja = sorted({p["a"].get("data-archivo") for p in pasos} - archivos_cajas)
    ok(not sin_caja, "cada archivo del recorrido tiene su caja en el diagrama", f"sin caja: {sin_caja}")
    citas_con_linea(a, repo, "HEAD")


# Se ejecuta en la página, dentro de Chrome sin pantalla: mide cada texto contra la forma de su nodo.
MEDIR = """<script>addEventListener('load', () => setTimeout(() => {
  const fuera = [];
  for (const g of document.querySelectorAll('[data-nodo]')) {
    const forma = g.querySelector('rect,polygon,ellipse,circle,path');
    if (!forma) { fuera.push(g.dataset.nodo + ' (sin forma)'); continue; }
    const f = forma.getBBox();
    for (const t of g.querySelectorAll('text')) {
      const b = t.getBBox();
      if (b.width && (b.x < f.x - 1 || b.y < f.y - 1 || b.x + b.width > f.x + f.width + 1 || b.y + b.height > f.y + f.height + 1))
        fuera.push(g.dataset.nodo + ': «' + t.textContent.trim().slice(0, 30) + '»');
    }
  }
  document.documentElement.setAttribute('data-revision', JSON.stringify(fuera));
}, 300));</script>"""


def medir(archivo: str, script: str = MEDIR, flags: tuple[str, ...] = ()):
    """Ejecuta `script` en la página dentro de Chrome sin pantalla y devuelve lo que deja en data-revision.
    Por defecto, los textos que se salen de su forma. None si no hay navegador."""
    nav = next((n for n in ("google-chrome", "chromium", "chromium-browser") if shutil.which(n)), None)
    if not nav:
        return None
    html = Path(archivo).read_text(encoding="utf-8")
    html = html.replace("</body>", script + "</body>") if "</body>" in html else html + script
    with tempfile.NamedTemporaryFile("w", suffix=".html", dir=Path(archivo).parent, delete=False, encoding="utf-8") as t:
        t.write(html)
    try:
        r = subprocess.run([nav, "--headless=new", "--disable-gpu", "--window-size=1280,900", "--virtual-time-budget=3000",
                            *flags, "--dump-dom", Path(t.name).resolve().as_uri()], capture_output=True, text=True, timeout=60)
    finally:
        Path(t.name).unlink()
    m = re.search(r'data-revision="([^"]*)"', r.stdout)
    return json.loads(m[1].replace("&quot;", '"').replace("&amp;", "&")) if m else ["no se pudo medir la página"]


def diagrama(archivo: str, repo: Path) -> None:
    """Diagrama de flujo (04): formas con significado, fallo, leyenda, un panel por paso y ningún texto fuera de su forma."""
    a = comun(archivo)
    print("Diagrama")
    nodos = a.con("data-nodo")
    tipos = [n["a"].get("data-tipo") for n in nodos]
    ok(len(nodos) >= 5, f"{len(nodos)} pasos marcados con data-nodo (5 o más)")
    ok(nodos and all(t in ("proceso", "decision", "inicio", "fin") for t in tipos) and "decision" in tipos,
       "cada paso tiene data-tipo (proceso, decision, inicio o fin), con al menos una decisión", f"tipos: {sorted(set(map(str, tipos)))}")
    ok(bool(a.con("data-fallo")), "los caminos de fallo están marcados (data-fallo)")
    ok(bool(a.con("data-leyenda")), "tiene leyenda (data-leyenda)")
    ids = {n["a"]["data-nodo"] for n in nodos}
    sin = sorted(ids - {d["a"]["data-detalle"] for d in a.con("data-detalle")})
    ok(nodos and not sin, "cada paso tiene su panel de detalle (data-detalle igual a su data-nodo)", f"sin panel: {sin[:5]}")
    fuera = medir(archivo)
    if fuera is None:
        print("  · sin Chrome: no se midió si algún texto se sale de su forma")
    else:
        ok(not fuera, "ningún texto se sale de su forma (medido en Chrome)", "fuera: " + "; ".join(fuera[:4]))
    citas_con_linea(a, repo, "HEAD")


def figuras(archivo: str) -> None:
    """Hoja de figuras (04): cada SVG funciona suelto (xmlns, viewBox, su propio style, sin variables de la página)."""
    a = comun(archivo)
    print("Figuras")
    html, _ = leer(archivo)
    svgs = re.findall(r"<svg\b[^>]*\bdata-figura[^>]*>.*?</svg>", html, re.S)
    ok(len(svgs) >= 2, f"{len(svgs)} figuras marcadas con data-figura (2 o más)")
    malas = []
    for svg in svgs:
        nombre = re.search(r'data-figura="([^"]*)"', svg)[1]
        abre = svg[:svg.index(">")]
        propias = set(re.findall(r"(--[\w-]+)\s*:", svg))
        usadas = set(re.findall(r"var\((--[\w-]+)", svg))
        if "xmlns=" not in abre or "viewBox" not in abre or "<style" not in svg or usadas - propias:
            malas.append(nombre + (f" (usa {', '.join(sorted(usadas - propias))})" if usadas - propias else ""))
    ok(svgs and not malas, "cada figura funciona suelta: xmlns, viewBox, su propio <style> y sin variables de la página",
       "no: " + "; ".join(malas[:4]))
    nombres = {re.search(r'data-figura="([^"]*)"', s)[1] for s in svgs}
    botones = {e["a"]["data-descargar"] for e in a.con("data-descargar")}
    ok(nombres and nombres <= botones, "cada figura tiene su botón de descarga (data-descargar)", f"sin botón: {sorted(nombres - botones)}")


# Pulsa [data-reproducir] y cuenta las animaciones en marcha que mueven algo (transform, translate, scale, top…).
MOVIMIENTO = """<script>addEventListener('load', () => setTimeout(() => {
  const mueve = (a) => a.effect && a.effect.getKeyframes().some((k) =>
    ['transform', 'translate', 'scale', 'rotate', 'top', 'left', 'bottom', 'right', 'offsetDistance']
      .some((p) => k[p] !== undefined && k[p] !== 'none' && k[p] !== ''));
  const b = document.querySelector('[data-reproducir]');
  if (b) b.click();
  setTimeout(() => {
    const en = document.getAnimations().filter((a) => a.playState === 'running');
    document.documentElement.setAttribute('data-revision', JSON.stringify({ boton: !!b, total: en.length, mueven: en.filter(mueve).length }));
  }, 150);
}, 300));</script>"""


def animacion(archivo: str) -> None:
    """Sandbox de animación (05): easing intercambiable, CSS final y movimiento reducido respetado (medido en Chrome)."""
    a = comun(archivo)
    print("Animación")
    eases = {e["a"]["data-ease"] for e in a.con("data-ease")}
    ok(len(eases) >= 3, f"{len(eases)} opciones de easing (data-ease, 3 o más)", f"hay: {sorted(eases)}")
    ok(bool(a.con("data-css-final")), "trae el CSS final para copiar (data-css-final)")
    normal = medir(archivo, MOVIMIENTO)
    if normal is None:
        print("  · sin Chrome: no se midió el movimiento")
        return
    if isinstance(normal, list):
        ok(False, "se pudo medir la animación", "; ".join(normal))
        return
    ok(normal["boton"] and normal["mueven"] > 0, f"al pulsar data-reproducir, algo se mueve ({normal['mueven']} animaciones con movimiento)",
       f"botón: {normal['boton']}, animaciones en marcha: {normal['total']}")
    reducido = medir(archivo, MOVIMIENTO, ("--force-prefers-reduced-motion",))
    ok(isinstance(reducido, dict) and reducido["mueven"] == 0,
       "con movimiento reducido, nada se desplaza ni crece (prefers-reduced-motion, medido en Chrome)",
       f"con movimiento reducido: {reducido}")


def prototipo(archivo: str, repo: Path) -> None:
    """Prototipo desechable (05): sin librerías, se entra con el teclado y dice qué decidió, qué dejó fuera y qué pregunta."""
    a = comun(archivo)
    print("Prototipo")
    html, _ = leer(archivo)
    ok(not re.search(r"<script[^>]*\bsrc=|\bimport\s|require\(", html), "sin librerías: ningún script externo ni import")
    entrar = a.con("data-entrar")
    ok(len(entrar) == 1 and (entrar[0]["tag"] == "button" or entrar[0]["a"].get("type") == "submit")
       and entrar[0]["a"].get("tabindex") != "-1", "el botón para entrar es un <button> al que llega el teclado (data-entrar)",
       f"es: {[e['tag'] for e in entrar]}")
    ids_label = {e["a"].get("for") for e in a.elementos if e["tag"] == "label"}
    campos = [e for e in a.elementos if e["tag"] in ("input", "select", "textarea") and e["a"].get("type") not in ("hidden", "submit")]
    sin = [e["a"].get("name") or e["a"].get("id") or e["tag"] for e in campos
           if e["a"].get("id") not in ids_label and not e["a"].get("aria-label") and not e["a"].get("aria-labelledby")
           and not (e["padre"] and e["padre"]["tag"] == "label")]
    ok(campos and not sin, f"cada campo ({len(campos)}) tiene su etiqueta", f"sin etiqueta: {sin}")
    ok(len(a.con("data-decision")) >= 3, f"{len(a.con('data-decision'))} decisiones de diseño a la vista (data-decision, 3 o más)")
    ok(bool(a.con("data-fuera")), f"dice lo que dejó fuera ({len(a.con('data-fuera'))}, data-fuera)")
    ok(len(a.con("data-pregunta")) >= 2, f"{len(a.con('data-pregunta'))} preguntas abiertas (data-pregunta, 2 o más)")
    citas_con_linea(a, repo, "HEAD")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("tipo", choices=["comun", "enfoques", "plan", "revision", "explicacion", "mapa", "diagrama", "figuras", "animacion", "prototipo"])
    ap.add_argument("archivo")
    ap.add_argument("--repo", type=Path, default=Path("."))
    ap.add_argument("--base", default="main")
    ap.add_argument("--rama", default="podio")
    x = ap.parse_args()
    if not Path(x.archivo).is_file():
        print(f"  ✘ no existe {x.archivo}")
        sys.exit(1)
    if x.tipo == "comun":
        comun(x.archivo)
    elif x.tipo in ("figuras", "animacion"):
        globals()[x.tipo](x.archivo)
    elif x.tipo in ("enfoques", "plan", "mapa", "diagrama", "prototipo"):
        globals()[x.tipo](x.archivo, x.repo)
    else:
        globals()[x.tipo](x.archivo, x.repo, x.base, x.rama)
    sys.exit(1 if fallos else 0)


if __name__ == "__main__":
    main()
