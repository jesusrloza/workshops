#!/usr/bin/env python3
"""Revisa un HTML que entregó el agente: lo común a todo el taller y las marcas de cada pedido.

Uso:
  revisar.py comun ARCHIVO
  revisar.py enfoques ARCHIVO --repo R
  revisar.py plan ARCHIVO --repo R
  revisar.py revision ARCHIVO --repo R --base main --rama podio
  revisar.py explicacion ARCHIVO --repo R --base main --rama podio
  revisar.py maqueta ARCHIVO
  revisar.py cortes ARCHIVO --repo R      (plan cuyos hitos son cortes verticales: data-capas)

Copia de html-agentes/scripts/revisar.py con maqueta y cortes añadidos (fase 12).

Las marcas (data-enfoque, data-criterio, data-severidad…) se le piden al agente en el prompt:
así una máquina comprueba lo que un humano tardaría en revisar a ojo.
Sale con 1 si algo falla. Solo biblioteca estándar.
"""
from __future__ import annotations

import argparse
import re
import shutil
import subprocess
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
    malas = []
    for ruta, n in citas:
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


def dom(archivo: str) -> Arbol | None:
    """El DOM después de ejecutar el JS (Chrome o Chromium sin pantalla); None si no hay navegador."""
    nav = next((n for n in ("google-chrome", "chromium", "chromium-browser") if shutil.which(n)), None)
    if not nav:
        return None
    r = subprocess.run([nav, "--headless=new", "--disable-gpu", "--virtual-time-budget=3000", "--dump-dom",
                        Path(archivo).resolve().as_uri()], capture_output=True, text=True, timeout=60)
    a = Arbol()
    a.feed(r.stdout)
    return a


def maqueta(archivo: str, repo: Path) -> None:
    """Maqueta interactiva (fase 12, 03): propuestas, escenarios difíciles, preguntas de producto y exportar."""
    a = comun(archivo)
    print("Maqueta")
    a = dom(archivo) or a   # las maquetas arman partes con JS: se cuentan las marcas que ve quien la abre
    props = {e["a"]["data-propuesta"] for e in a.con("data-propuesta")}
    ok(len(props) >= 3, f"{len(props)} propuestas distintas con data-propuesta (3 o más)", f"hay: {sorted(props)}")
    esc = {e["a"]["data-escenario"] for e in a.con("data-escenario")}
    ok(len(esc) >= 5, f"{len(esc)} escenarios con data-escenario (5 o más)", f"hay: {sorted(esc)}")
    ok(len(a.con("data-pregunta")) >= 2, f"{len(a.con('data-pregunta'))} preguntas de producto con data-pregunta (2 o más)")
    ok(bool(a.con("data-exportar")), "tiene un botón para exportar las decisiones como prompt (data-exportar)")
    ok("inventad" in Path(archivo).read_text(encoding="utf-8").lower(), "avisa que los datos son inventados")


CAPAS = {"datos", "api", "pagina", "prueba"}


def cortes(archivo: str, repo: Path) -> None:
    """Plan por cortes verticales (fase 12, 03): el plan de siempre y cada hito atraviesa capas."""
    plan(archivo, repo)
    print("Cortes verticales")
    hitos = leer(archivo)[1].con("data-hito")
    malos = [h["a"]["data-hito"] for h in hitos
             if len(set((h["a"].get("data-capas") or "").split()) & CAPAS) < 2 or "prueba" not in (h["a"].get("data-capas") or "")]
    ok(hitos and not malos, "cada hito es un corte vertical: data-capas con 2 o más de datos/api/pagina/prueba, siempre con prueba",
       f"no lo son: {malos}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("tipo", choices=["comun", "enfoques", "plan", "revision", "explicacion", "maqueta", "cortes"])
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
    elif x.tipo in ("enfoques", "plan", "maqueta", "cortes"):
        globals()[x.tipo](x.archivo, x.repo)
    else:
        globals()[x.tipo](x.archivo, x.repo, x.base, x.rama)
    sys.exit(1 if fallos else 0)


if __name__ == "__main__":
    main()
