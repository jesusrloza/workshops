"""Genera los diagramas SVG de docs/assets/diagrams. Uso: python3 scripts/gen-diagrams.py docs/assets/diagrams"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "_shared"))
from diagrams import *  # noqa: E402,F401,F403

# 00: qué skill ayuda en cada momento de una tarea
d = D("mapa", 860, 300, "En qué momento de una tarea ayuda cada skill: pensar, construir, revisar y recordar; la interfaz cruza los tres primeros")
cols = [("Pensar", "lightbulb", ["grill-me", "brainstorming", "/sharpen"]),
        ("Construir", "hammer", ["ponytail", "tdd", "/poteto-mode"]),
        ("Revisar", "scan-search", ["ponytail-review", "/interrogate", "systematic-debugging"]),
        ("Recordar", "brain", ["/reflect", "/meditate", "/ruminate"])]
for i, (t, ico, sk) in enumerate(cols):
    x = 20 + i * 210
    d.rect(x, 20, 190, 160, "d-p" if t == "Construir" else "d-box")
    d.icon(x + 14, 33, ico, 20)
    d.text(x + 44, 48, t, anchor="start")
    for k, s in enumerate(sk): d.text(x + 16, 84 + k * 30, s, "d-mono", "start")
    if i < 3: d.arrow(x + 191, 100, x + 208, 100)
d.rect(20, 205, 610, 75, "d-t"); d.icon(34, 218, "palette", 20)
d.text(64, 233, "Si hay interfaz", anchor="start")
d.text(36, 262, "frontend-design · modern-web-guidance · impeccable · web-design-guidelines", "d-mono", "start")
d.save()

# 00: carga progresiva, con los tamaños reales del skill ponytail
d = D("carga", 860, 210, "Carga progresiva: la descripción siempre está en contexto; el cuerpo entra cuando la tarea lo pide; los archivos, solo si el cuerpo los nombra")
for i, (t, a, b, cls) in enumerate([("1 · Descripción", "siempre en contexto", "unas líneas por skill", "d-p"),
                                    ("2 · SKILL.md", "cuando la tarea lo pide", "ponytail: 3.5 KB", "d-box"),
                                    ("3 · Scripts y guías", "si SKILL.md los nombra", "sin límite: no ocupan hasta leerse", "d-box")]):
    x = 20 + i * 285
    d.box(x, 50, 250, 100, t, a, cls, sub2=b)
    if i < 2: d.arrow(x + 251, 100, x + 283, 100)
d.text(430, 30, "de lo que siempre pesa a lo que casi nunca pesa", "d-mut")
d.text(430, 185, "Por eso puedes tener varios instalados, y por eso la descripción decide si se usan.", "d-sm")
d.save()

# 01: la escalera de ponytail, recorrida con el encargo del ejercicio
pel = ["¿Hace falta?", "¿Ya está en el repo?", "¿Lo trae la plataforma?", "¿Hay una dependencia?", "¿Cabe en una línea?", "Lo mínimo que funcione"]
d = D("escalera", 860, 400, "La escalera de ponytail: seis preguntas antes de escribir código; se para en la primera que resuelve el problema")
nod = {}
for i, t in enumerate(pel):
    x, y = 20 + i * 62, 20 + i * 62
    d.box(x, y, 250, 46, f"{i+1} · {t}", cls="d-p" if i == 5 else "d-box", key=f"p{i+1}")
    nod[f"p{i+1}"] = (690, min(y, 300))
with d.static():
    d.text(560, 48, "Te paras en la primera que resuelve el problema", "d-mut")
d.anim(nodes=nod, pw=310, fields=(("pieza", "q"), ("decide", "r")), steps=[
    dict(at="p1", q="festivos, hora límite", r="nadie lo pidió: fuera",
         cap="El encargo: fecha de recogida, ni en el pasado ni en lunes. Lo que nadie pidió se queda fuera."),
    dict(at="p2", q="reglas y mensajes", r="validar() y #aviso ya existen", chg="q r",
         cap="Antes de crear nada, mira el repo: validar() ya devuelve errores y #aviso ya los enseña."),
    dict(at="p3", q="el calendario", r="<input type=\"date\">", chg="q r",
         cap="¿Un calendario propio? El navegador ya trae uno, con teclado e idioma incluidos."),
    dict(at="p4", q="una librería de fechas", r="no hay, y no se añade", chg="q r",
         cap="No hay ninguna dependencia instalada que ayude, y no se añade una para unas líneas."),
    dict(at="p5", q="fecha < hoy", r="una comparación de textos", chg="q r",
         cap="AAAA-MM-DD se ordena igual como texto que como fecha: el pasado se descarta en una línea."),
    dict(at="p6", q="la regla de los lunes", r="un if, y su prueba", chg="q r",
         cap="Solo queda un if nuevo. Como es una regla, deja una prueba: perezoso no es descuidado."),
])
d.save()

# 02: el ciclo de brainmaxxing, con la corrección real del ejercicio
d = D("memoria", 860, 330, "El ciclo de brainmaxxing: corriges, /reflect lo escribe en brain/, la sesión siguiente lo lee y /meditate lo poda")
d.box(20, 30, 180, 70, "Sesión 1", "tú corriges", icon="user", key="s1")
d.box(240, 30, 180, 70, "/reflect", "lo escribe", icon="pencil-ruler", key="re")
d.box(460, 30, 180, 70, "brain/", "Markdown en el repo", "d-p", icon="brain", key="br")
d.box(680, 30, 160, 70, "Sesión 2", "ya lo aplica", icon="bot", key="s2")
d.box(460, 240, 180, 70, "/meditate", "poda y ordena", icon="refresh-cw", key="me")
for a, b in ((200, 240), (420, 460), (640, 680)): d.arrow(a + 1, 65, b - 2, 65)
with d.static(): d.arrow(550, 238, 550, 102, both=True)
d.anim(nodes={"s1": 110, "re": 330, "br": 550, "s2": 740, "me": 550}, lane=130, pw=330,
       fields=(("dónde", "w"), ("qué", "q")), steps=[
    dict(at="s1", w="la conversación", q="«10 dígitos, sin guiones»",
         cap="Corriges al agente: los teléfonos son de 10 dígitos y la regla va en encargos.js, no en el HTML."),
    dict(at="re", w="la conversación", q="¿qué vale la pena guardar?", chg="q",
         cap="Suele apuntarlo en el momento; /reflect relee la sesión al cerrar y recoge lo que se haya escapado."),
    dict(at="br", w="un .md en brain/", q="la regla y su porqué", chg="w q",
         cap="Lo escribe en brain/, en Markdown y dentro del repo: lo lees, lo corriges y pasa por el PR."),
    dict(at="s2", w="el índice, por un hook", q="lee la nota y la aplica", chg="w q",
         cap="Otra sesión, sin memoria de la primera: un hook le enseña el índice y abre la nota que le toca."),
    dict(at="me", w="todo brain/", q="junta, corrige y borra", chg="w q",
         cap="De vez en cuando, /meditate repasa las notas: quita las viejas y mejora tus skills con ellas."),
])
d.save()
