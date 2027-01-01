"""Genera los diagramas SVG de docs/assets/diagrams. Uso: python3 scripts/gen-diagrams.py docs/assets/diagrams

Colores: morado (d-p) = persona · ámbar (d-a) = agente · blanco (d-box) = máquina determinista (scripts, CI)."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "_shared"))
from diagrams import *  # noqa: E402,F401,F403  (D…)

# Texto más grande que el de _shared (a pedido del usuario, 21-12-2026). Va dentro de cada SVG; en la página
# se aplica a todos los diagramas en línea, que en este taller son todos de este archivo.
GRANDE = ('<style>.d-txt{font-size:16px}.d-mut,.d-sm,.d-mono{font-size:14px}.d-ttl{font-size:12.5px}'
          '.dg-pkt text{font-size:14px}</style>')

# 00: la planta. Una orden de trabajo pasa del taller de planos (contigo) a la línea (sin ti) y vuelve a ti al final.
d = D("tarea", 1100, 222, "La planta: en el taller de planos decides y firmas el contrato; en la línea trabajan el agente y las máquinas; al final lees la evidencia")
cols = [("triaje", "Triaje", "¿entra?", "d-p", "clipboard-check"), ("spec", "Contrato", "spec y pruebas", "d-p", "drafting-compass"),
        ("agente", "Agente", "su worktree", "d-a", "hard-hat"), ("check", "check.sh", "hook Stop", "d-box", "siren"),
        ("revisor", "Revisor", "contexto nuevo", "d-a", "scan-search"), ("riesgo", "Riesgo", "¿quién revisa?", "d-box", "gauge"),
        ("evidencia", "Evidencia", "la lees tú", "d-p", "stamp"), ("merge", "Merge", "a main", "d-box", "warehouse")]
d.el.append(GRANDE)
x0, w, gap, y = 26, 118, 16, 56
nodes = {}
for i, (key, t, sub, cls, ico) in enumerate(cols):
    x = x0 + i * (w + gap)
    d.rect(x, y, w, 76, f"{cls} n-{key}")          # ícono arriba, centrado: en cajas angostas no se encima con el título
    d.icon(x + w / 2 - 10, y + 8, ico, 20)
    d.text(x + w / 2, y + 50, t)
    d.text(x + w / 2, y + 68, sub, "d-mut")
    nodes[key] = x + w / 2
xs = lambda i: x0 + i * (w + gap)
# Naves: el taller de planos y la salida son tuyos; la línea, no.
for i0, i1, lbl, cls in ((0, 1, "TALLER DE PLANOS · CONTIGO", "d-zp"), (2, 5, "LÍNEA · SIN TI", "d-zone"), (6, 7, "SALIDA · CONTIGO", "d-zp")):
    d.rect(xs(i0) - 8, y - 30, xs(i1) + w - xs(i0) + 16, 140, cls, r=14)
    d.text(xs(i0), y - 12, lbl, "d-ttl", anchor="start")
# La banda transportadora bajo la línea: se mueve (salvo con movimiento reducido).
bx, bw = xs(2) - 4, xs(5) + w - xs(2) + 8
d.el.append('<style>@keyframes banda{to{stroke-dashoffset:-24}}.banda{stroke:var(--dg-line,#94a3b8);stroke-width:3;stroke-dasharray:12 12;fill:none;animation:banda 1.2s linear infinite}'
            '@media (prefers-reduced-motion:reduce){.banda{animation:none}}</style>')
d.rect(bx, y + 82, bw, 16, "d-box", r=8)
d.el.append(f'<line x1="{bx+8}" y1="{y+90}" x2="{bx+bw-8}" y2="{y+90}" class="banda"/>')
for i, (a_, b_) in enumerate(zip(cols, cols[1:])):
    d.arrow(nodes[a_[0]] + w / 2, y + 38, nodes[b_[0]] - w / 2 - 2, y + 38)
d.arrow(0, 0, 0, 0, path=f"M{nodes['check']} {y+98} C{nodes['check']} {y+140} {nodes['agente']+44} {y+140} {nodes['agente']+6} {y+104}", kind="no")
d.text((nodes["check"] + nodes["agente"]) / 2, y + 156, "en rojo, vuelve al agente (máx. 3)", "d-mut")
d.text(xs(7) + w, y + 156, "morado: tú · ámbar: agente · blanco: máquina", "d-mut", anchor="end")
d.anim(nodes, [
    dict(at="triaje", who="persona", st="#3: multa negativa", chg="who st",
         cap="Ticket #3: devolver antes de tiempo da una multa negativa. Tú decides si entra: sí, es un bug de dinero."),
    dict(at="spec", who="persona", st="prueba: multa ≥ 0", chg="st",
         cap="Escribes qué es «hecho»: una prueba de que la multa nunca es negativa. En su commit, y el agente no la edita."),
    dict(at="agente", who="agente", st="arregla multas.ts", chg="who st",
         cap="Un agente toma la tarea en su worktree. Tú ya no estás: puedes escribir la siguiente spec."),
    dict(at="check", who="máquina", st="check.sh: rojo", chg="who st", drop=1,
         cap="Quiere terminar. El hook Stop ejecuta check.sh, ve una prueba en rojo y no lo deja: vuelve al agente."),
    dict(at="check", who="máquina", st="check.sh: verde", chg="st", back=1,
         cap="Segundo intento: todo en verde. Ahora sí puede abrir el PR, con la salida del check como evidencia."),
    dict(at="revisor", who="agente", st="1 hallazgo, hecho", chg="who st",
         cap="Otro agente, con contexto nuevo, revisa el diff con REVIEW.md. El autor arregla. Como mucho, 3 rondas."),
    dict(at="riesgo", who="máquina", st="multas: riesgo ALTO", chg="who st", drop=1,
         cap="Un script mira las rutas del PR: toca src/multas.ts, que mueve dinero. Riesgo alto: lo revisa una persona."),
    dict(at="evidencia", who="persona", st="12 líneas + salida", chg="who st",
         cap="Te llega en verde: lees la prueba, la salida del check y las 12 líneas. Unos minutos, no una tarde."),
    dict(at="merge", who="máquina", st="en main, medido", chg="who st", back=1,
         cap="Merge. El costo, las rondas y si hay que revertirlo se anotan: con eso ajustas las reglas la semana que viene."),
], lane=244, pw=244, h=340, fields=(("quién", "who"), ("estado", "st")))
d.save()

# 02: el contrato del ticket #3, del borrador a la línea. Las cifras son las de la corrida real de la guía.
d = D("contrato", 1100, 222, "El contrato: el agente redacta, tú decides y firmas, pruebas que las pruebas no se dejan engañar, y la línea lo cumple sin tocarlo")
d.el.append(GRANDE)
est = [("ticket", "Ticket #3", "multa −70", "d-p", "receipt-text"), ("redacta", "Agente redacta", "borrador/", "d-a", "pencil-ruler"),
       ("firma", "Tú firmas", "contrato-03", "d-p", "stamp"), ("galga", "Mal arreglo", "¿lo atrapan?", "d-box", "ruler"),
       ("linea", "Agente cumple", "una línea", "d-a", "hard-hat"), ("verde", "check.sh", "verde", "d-box", "badge-check")]
x0, w, gap, y = 46, 140, 36, 56
nodes = {}
for i, (key, t, sub, cls, ico) in enumerate(est):
    x = x0 + i * (w + gap)
    d.rect(x, y, w, 76, f"{cls} n-{key}")
    d.icon(x + w / 2 - 10, y + 8, ico, 20)
    d.text(x + w / 2, y + 50, t)
    d.text(x + w / 2, y + 68, sub, "d-mut")
    nodes[key] = x + w / 2
for a_, b_ in zip(est, est[1:]):
    d.arrow(nodes[a_[0]] + w / 2, y + 38, nodes[b_[0]] - w / 2 - 2, y + 38)
xs = lambda i: x0 + i * (w + gap)
for i0, i1, lbl, cls in ((0, 3, "TALLER DE PLANOS · CONTIGO", "d-zp"), (4, 5, "LÍNEA · SIN TI", "d-zone")):
    d.rect(xs(i0) - 10, y - 30, xs(i1) + w - xs(i0) + 20, 122, cls, r=14)
    d.text(xs(i0), y - 12, lbl, "d-ttl", anchor="start")
d.icon(nodes["firma"] + w / 2 + 6, y + 104, "shield", 18, "d-ico-ok")
d.text(nodes["firma"] + w / 2 + 30, y + 118, "deny: Edit(/tests/aceptacion/**)", "d-mono", anchor="start")
d.anim(nodes, [
    dict(at="ticket", pr="5 pruebas, todas ✔", mu="−70", chg="pr mu",
         cap="El ticket #3: devolver el mismo día da una multa de −70, y las 5 pruebas del proyecto pasan igual."),
    dict(at="redacta", pr="12 nuevas: 7 ✔ 5 ✘", mu="−70", chg="pr",
         cap="El agente redacta spec y pruebas en borrador/. Fallan 5 de 12, todas por la multa negativa. 0.54 USD."),
    dict(at="redacta", pr="+ «tapa deuda real»", mu="−70", chg="pr",
         cap="Y encuentra algo que el ticket no decía: el −70 se resta de la deuda, y un socio con 50 sigue pidiendo."),
    dict(at="firma", pr="4 decisiones, #11 y #12", mu="−70", chg="pr",
         cap="Tú contestas las 4 preguntas de producto, abres dos tickets y mueves todo a su sitio. Commit y etiqueta."),
    dict(at="galga", pr="Math.abs: 5 ✘", mu="+70", chg="pr mu", drop=1,
         cap="Pruebas un mal arreglo, Math.abs: ahora cobra 70 por devolver antes. La propiedad «nunca baja» lo atrapa."),
    dict(at="linea", pr="12 ✔ · contrato intacto", mu="0", chg="pr mu",
         cap="La línea: el agente cambia una línea (Math.max(0, …)) en 26 s y 0.30 USD. No toca el contrato."),
    dict(at="verde", pr="17 ✔ · diff vacío", mu="0", chg="pr", back=1,
         cap="check.sh en verde y git diff contrato-03 -- tests vacío. Eso se comprueba con git, no con confianza."),
], lane=196, pw=272, h=268, fields=(("pruebas", "pr"), ("multa", "mu")))
d.save()

# 00: la fábrica completa, de la señal al bucle externo (la misma figura de propuestas.html, con el estilo del curso).
# Tres renglones en serpiente; dos vueltas: check.sh en rojo devuelve la tarea y la mejora vuelve a las señales.
d = D("flujo", 1100, 510, "La fábrica completa: de las señales al merge, con el hook Stop que devuelve la tarea en rojo y el bucle externo que cambia las reglas")
d.el.append(GRANDE)
W, H_, G, X0 = 178, 84, 34, 34
cx = lambda i: X0 + i * (W + G) + W / 2
Y = [56, 206, 356]
def est(i, fila, t, sub, cls, ico):
    x, y = cx(i) - W / 2, Y[fila]
    d.rect(x, y, W, H_, cls)
    d.icon(cx(i) - 10, y + 9, ico, 20)
    d.text(cx(i), y + 53, t)
    d.text(cx(i), y + 73, sub, "d-mut")
for i, (t, sub, cls, ico) in enumerate([("Señales", "tickets, errores, uso", "d-box", "receipt-text"), ("Triaje", "¿se construye?", "d-p", "clipboard-check"),
        ("Contrato", "spec y pruebas, con deny", "d-p", "drafting-compass"), ("Plano", "maqueta y cortes", "d-p", "pencil-ruler"),
        ("Hilos", "uno por tarea, ≤ 3", "d-a", "boxes")]):
    est(i, 0, t, sub, cls, ico)
for i, (t, sub, cls, ico) in zip([4, 3, 2, 1], [("Implementa", "su worktree, verify", "d-a", "hard-hat"), ("check.sh", "hook Stop", "d-box", "siren"),
        ("Revisor", "contexto nuevo", "d-a", "scan-search"), ("Riesgo", "0 · 1 · 2 personas", "d-box", "gauge")]):
    est(i, 1, t, sub, cls, ico)
for i, (t, sub, cls, ico) in zip([1, 2, 3], [("Evidencia", "la lees tú", "d-p", "stamp"), ("Merge", "flags, gradual", "d-box", "warehouse"),
        ("Mejora", "medir y ajustar", "d-p", "layout-dashboard")]):
    est(i, 2, t, sub, cls, ico)
m = lambda f: Y[f] + H_ / 2
for i in range(4):
    d.arrow(cx(i) + W / 2, m(0), cx(i + 1) - W / 2 - 2, m(0))
d.arrow(cx(4), Y[0] + H_, cx(4), Y[1] - 3)
for i in (4, 3, 2):
    d.arrow(cx(i) - W / 2, m(1), cx(i - 1) + W / 2 + 2, m(1))
d.arrow(cx(1), Y[1] + H_, cx(1), Y[2] - 3)
for i in (1, 2):
    d.arrow(cx(i) + W / 2, m(2), cx(i + 1) - W / 2 - 2, m(2))
# check.sh en rojo devuelve la tarea a quien la hizo: sale de arriba de check.sh y entra por arriba de Implementa, lejos de la flecha de Hilos.
# El último punto de control va de lado, para que la punta de la flecha siga la curva.
d.arrow(0, 0, 0, 0, kind="no", path=f"M{cx(3)+40} {Y[1]} C{cx(3)+40} {Y[1]-36} {cx(4)-96} {Y[1]-36} {cx(4)-60} {Y[1]-5}")
d.text((cx(3) + cx(4)) / 2 - 8, Y[1] - 40, "rojo: vuelve (máx. 3)", "d-mut")
# La mejora cambia las reglas y vuelve a las señales por la columna libre de la izquierda.
d.arrow(0, 0, 0, 0, kind="p", path=f"M{cx(3)} {Y[2]+H_} V{Y[2]+H_+26} H{cx(0)} V{Y[0]+H_+4}")
d.text((cx(0) + cx(3)) / 2, Y[2] + H_ + 50, "nuevas señales y reglas", "d-mut")
d.rect(cx(1) - W / 2 - 12, Y[1] - 16, cx(4) - cx(1) + W + 24, H_ + 30, "d-zone", r=14)
d.text(cx(1) - W / 2, Y[1] - 24, "LÍNEA · SIN TI", "d-ttl", anchor="start")
d.text(X0, 30, "MORADO: TÚ · ÁMBAR: AGENTE · BLANCO: MÁQUINA", "d-ttl", anchor="start")
d.save()

# 00: los cinco niveles de Dan Shapiro como tarjetas: dónde se queda casi todo el mundo (3) y la meta (4), con el salto entre los dos.
d = D("niveles", 1100, 290, "Los niveles 0 a 5: casi todos se quedan en el 3, revisando diffs; la meta del taller es el 4, spec y evidencia")
d.el.append(GRANDE)
niv = [("Manual", "Todo lo escribes tú", ""), ("Tareas sueltas", "«Escribe esta prueba»", "tu trabajo no cambia"),
       ("Pareja", "En flujo con el agente", "aquí está el 90 %"), ("Tu vida son diffs", "Varios agentes;", "revisas todo el día"),
       ("Spec y evidencia", "Spec y pruebas antes,", "evidencia después"), ("A oscuras", "Nadie lee el código;", "pocos y discutido")]
cw, cg, cx0, cy = 168, 10, 21, 78
for k, (t, l1, l2) in enumerate(niv):
    x = cx0 + k * (cw + cg)
    d.rect(x, cy, cw, 118, "d-a" if k == 4 else "d-box", r=14)
    d.text(x + 14, cy + 26, f"NIVEL {k}" + (" · LA META" if k == 4 else ""), "d-ttl", anchor="start")
    d.text(x + 14, cy + 54, t, anchor="start")
    d.text(x + 14, cy + 80, l1, "d-mut", anchor="start")
    d.text(x + 14, cy + 99, l2, "d-mut", anchor="start")
c3, c4 = cx0 + 3 * (cw + cg) + cw / 2, cx0 + 4 * (cw + cg) + cw / 2
# Alfiler «casi todos, aquí» sobre el 3 y la diana sobre el 4.
d.icon(c3 - 14, cy - 44, "map-pin", 28)
d.text(c3 - 20, cy - 26, "casi todos se quedan aquí", "d-mut", anchor="end")
d.el.append("<style>.d-ico.d-meta{stroke:var(--dg-a,#d97706);stroke-width:2.5}</style>")
d.icon(c4 - 16, cy - 46, "target", 32, "d-meta")
d.text(c4 + 24, cy - 26, "la meta del taller", "d-txt", anchor="start")
# El salto: del 3 al 4, por debajo.
d.arrow(0, 0, 0, 0, kind="p", path=f"M{c3} {cy+122} C{c3} {cy+160} {c4-40} {cy+164} {c4-6} {cy+124}")
d.text((c3 + c4) / 2, cy + 184, "el salto: dejar de ser quien comprueba", "d-txt")
d.save()

# 06: varias a la vez. Una sesión que solo lee reparte; tú firmas; hilos.sh lanza 3 carriles sin archivos en común; se une a main.
d = D("hilos", 1100, 340, "Varias a la vez: la sesión principal reparte, tú firmas el plan, hilos.sh lanza tres hilos que no comparten archivos y al final se unen a main")
d.el.append(GRANDE)
yc = 153
d.box(26, yc - 48, 150, 96, "Sesión principal", "solo lee", "d-a", sub2="0.53 USD")
d.box(206, yc - 48, 150, 96, "Plan firmado", "docs/hilos.json", "d-p", mono=True, sub2="lo firmas tú")
d.box(386, yc - 48, 140, 96, "hilos.sh", "≤ 3, sin choques", "d-box", sub2="worktree por hilo")
d.arrow(178, yc, 204, yc)
d.arrow(358, yc, 384, yc)
carriles = [("hilo-1-buscar", "public/index.html", 70), ("hilo-2-devolver", "public/cuenta.html", 350), ("hilo-10-inventario-csv", "src/servidor.ts", 42)]
lx, lw, lh = 566, 330, 70
for k, (rama, arch, seg) in enumerate(carriles):
    y = 30 + k * 88
    d.rect(lx, y, lw, lh, "d-a")
    d.text(lx + 14, y + 24, rama, "d-mono", anchor="start")
    d.text(lx + 14, y + 44, arch + " + su prueba", "d-mut", anchor="start")
    d.rect(lx + 14, y + 54, 300 * seg / 350, 8, "d-box", r=4)       # la barra: lo que tardó, a escala
    d.text(lx + lw - 12, y + 24, f"{seg} s", "d-mut", anchor="end")
    d.arrow(0, 0, 0, 0, path=f"M528 {yc} C548 {yc} 544 {y + lh / 2} {lx - 4} {y + lh / 2}")
    d.arrow(0, 0, 0, 0, path=f"M{lx + lw + 2} {y + lh / 2} C918 {y + lh / 2} 912 {yc} {924} {yc}")
d.box(926, yc - 48, 150, 96, "main", "check en verde", "d-box", sub2="tú unes las 3")
d.text(26, 306, "la barra es lo que tardó cada hilo: el más lento marca el ritmo (352 s en paralelo, 462 s uno tras otro) y el costo es el mismo", "d-mut", anchor="start")
d.text(26, 330, "morado: tú · ámbar: agente · blanco: máquina", "d-mut", anchor="start")
d.save()

# 07: la cola. Las reglas eligen; el cupo y los archivos se liberan al firmar. Los pasos son los de la corrida real de la guía.
d = D("cola", 1100, 236, "La cola: tú firmas las tareas, las reglas eligen cuál entra, la línea la hace, tú firmas el resultado y al llegar a main se liberan sus archivos")
d.el.append(GRANDE)
est_c = [("cola", "Cola firmada", "docs/cola.json", "d-p", "clipboard-check"), ("reglas", "Reglas", "¿cupo y archivos?", "d-box", "ruler"),
         ("linea", "Línea", "agente y revisor", "d-a", "hard-hat"), ("firma", "Tu firma", "lees la evidencia", "d-p", "stamp"),
         ("main", "main", "check en verde", "d-box", "warehouse")]
x0, w, gap, y = 22, 176, 44, 50
nodes = {}
for i, (key, t, sub, cls, ico) in enumerate(est_c):
    x = x0 + i * (w + gap)
    d.rect(x, y, w, 80, f"{cls} n-{key}")
    d.icon(x + w / 2 - 10, y + 9, ico, 20)
    d.text(x + w / 2, y + 52, t)
    d.text(x + w / 2, y + 71, sub, "d-mut")
    nodes[key] = x + w / 2
for a_, b_ in zip(est_c, est_c[1:]):
    d.arrow(nodes[a_[0]] + w / 2, y + 40, nodes[b_[0]] - w / 2 - 2, y + 40)
xi, xf = nodes["linea"] - w / 2 - 14, nodes["firma"] + w / 2 + 14
d.rect(xi, y - 30, xf - xi, 124, "d-zone", r=14)
d.text(xi + 14, y - 12, "EN PROCESO: MÁXIMO 3, CON TU FIRMA", "d-ttl", anchor="start")
d.arrow(0, 0, 0, 0, kind="p", path=f"M{nodes['main']} {y+82} V{y+122} H{nodes['reglas']} V{y+84}")
d.text((nodes["reglas"] + nodes["main"]) / 2, y + 144, "al firmar se liberan su sitio y sus archivos: entra la siguiente", "d-mut")
d.text(x0, y + 172, "morado: tú · ámbar: agente · blanco: máquina", "d-mut", anchor="start")
d.anim(nodes, [
    dict(at="cola", t="#8, #12, #13", st="firmadas", chg="t st",
         cap="Firmas tres tareas con sus criterios. La #8 y la #13 cambian el mismo archivo: public/index.html."),
    dict(at="reglas", t="#8 y #12", st="entran", chg="t st", back=1,
         cap="Las reglas: hay sitio y sus archivos están libres. Entran las dos, cada una en su worktree."),
    dict(at="reglas", t="#13", st="espera a #8", chg="t st", drop=1,
         cap="La #13 no entra: public/index.html lo tiene la #8. No hay conflicto que resolver, solo un turno."),
    dict(at="linea", t="#8 y #12", st="en la línea", chg="t st",
         cap="Cada una pasa sola por el agente, el check, el revisor y otra vez el check. 84 y 110 segundos."),
    dict(at="firma", t="#8 y #12", st="en verde", chg="st",
         cap="Las dos esperan tu firma. No trabaja nadie, pero la #13 sigue fuera: la #8 aún tiene su archivo."),
    dict(at="main", t="#8 y #12", st="hechas", chg="st", back=1,
         cap="Firmas. El check corre con main ya dentro de la rama, y solo en verde pasa a main."),
    dict(at="linea", t="#13", st="en la línea", chg="t st",
         cap="El archivo quedó libre y entra la #13. La hizo esperar tu firma, no un agente."),
], lane=230, pw=200, h=302, fields=(("tarea", "t"), ("estado", "st")))
d.save()

# 00: ilustración del molde defectuoso (idea de Lauren Tan, «each copy makes the next copy more likely», llevada a la planta).
# SVG a mano: papel cálido, trazo tembloroso con feTurbulence; las piezas salen una a una (quietas con movimiento reducido).
# 08: el bucle externo. Los escenarios miran main desde fuera; lo que falla vuelve como ticket, sin contar el escenario.
d = D("bucle", 1100, 262, "El bucle externo: la línea entrega a main, los escenarios ocultos miden main desde fuera, el reporte dice qué falla y tú lo conviertes en un ticket sin contar el escenario")
d.el.append(GRANDE)
est_b = [("cola", "Cola", "tickets firmados", "d-p", "clipboard-check"), ("linea", "Línea", "check y revisor", "d-a", "hard-hat"), ("main", "main", "todo en verde", "d-box", "warehouse"),
         ("esc", "Escenarios", "miden desde fuera", "d-box", "scan-search"), ("rep", "Reporte", "qué te toca", "d-box", "gauge")]
x0, w, gap, y = 22, 176, 44, 50
nodes = {}
for i, (key, t, sub, cls, ico) in enumerate(est_b):
    x = x0 + i * (w + gap)
    d.rect(x, y, w, 80, f"{cls} n-{key}")
    d.icon(x + w / 2 - 10, y + 9, ico, 20)
    d.text(x + w / 2, y + 52, t)
    d.text(x + w / 2, y + 71, sub, "d-mut")
    nodes[key] = x + w / 2
for a_, b_ in zip(est_b, est_b[1:]):
    d.arrow(nodes[a_[0]] + w / 2, y + 40, nodes[b_[0]] - w / 2 - 2, y + 40)
for i0, i1, lbl in ((0, 2, "DENTRO: EL AGENTE LO VE"), (3, 4, "FUERA: NO SABE QUE EXISTE")):
    d.rect(x0 + i0 * (w + gap) - 14, y - 30, (i1 - i0) * (w + gap) + w + 28, 124, "d-zone", r=14)
    d.text(x0 + i0 * (w + gap), y - 12, lbl, "d-ttl", anchor="start")
d.arrow(0, 0, 0, 0, kind="p", path=f"M{nodes['rep']} {y+82} V{y+136} H{nodes['cola']} V{y+84}")
d.text((nodes["cola"] + nodes["rep"]) / 2, y + 158, "tú: el fallo vuelve como ticket, sin contar el escenario", "d-mut")
d.text(x0, y + 190, "morado: tú · ámbar: agente · blanco: máquina", "d-mut", anchor="start")
d.anim(nodes, [
    dict(at="main", t="#2 devolver", st="en verde", chg="t st",
         cap="La #2 llegó a main con el check en verde y el revisor conforme: la multa se ve antes de confirmar."),
    dict(at="esc", t="página de ayer", st="7 de 10", chg="t st", drop=1,
         cap="Un escenario deja la pregunta abierta dos días y confirma. La pantalla decía «no hay multa»; se cobran 20."),
    dict(at="rep", t="página de ayer", st="nunca ha pasado", chg="st",
         cap="El reporte lo pone en «Lo que te toca». No se rompió: nadie había preguntado por eso."),
    dict(at="cola", t="#14", st="con criterios", chg="t st",
         cap="Tú decides qué debe pasar y firmas la #14. El ticket cuenta el comportamiento, no el escenario."),
    dict(at="linea", t="#14", st="1 ronda, 1.27 USD", chg="st",
         cap="La línea la hace como cualquier otra. No sabe que hay un escenario esperando."),
    dict(at="esc", t="#14 y #15", st="9 de 10", chg="t st", back=1,
         cap="Con la #14 y la #15 en main, pasan 9. Como el agente no conocía el examen, el número vale."),
], lane=258, pw=236, h=330, fields=(("qué", "t"), ("estado", "st")))
d.save()

def ilustracion_molde(out):
    W, H = 1000, 400
    def pieza(x, y, k, cls="m-pz"):
        # Una placa con un agujero; el defecto es la muesca roja del borde superior.
        return (f'<g class="{cls}" style="--i:{k}"><rect x="{x}" y="{y}" width="64" height="46" rx="7" class="m-placa"/>'
                f'<circle cx="{x+32}" cy="{y+29}" r="8" class="m-hueco"/><path d="M{x+22} {y} l10 15 l10 -15 z" class="m-def"/></g>')
    xs = [236 + k * 104 for k in range(5)]
    piezas = "".join(pieza(x, 232, k) for k, x in enumerate(xs))
    # Al final de la banda, la pila: ya no es una pieza, es el patrón.
    pos = [(800, 232), (858, 232), (916, 232), (829, 188), (887, 188), (858, 144)]
    pila = "".join(pieza(x, y, 5 + k) for k, (x, y) in enumerate(pos))
    flechas = "".join(f'<path d="M{x+68} 200 h30 l-8 -7 m8 7 l-8 7" class="m-flecha m-pz" style="--i:{k}"/>' for k, x in enumerate(xs[:4]))
    copias = "".join(f'<text x="{x+84}" y="186" class="m-sm m-pz" style="--i:{k}" text-anchor="middle">copia</text>' for k, x in enumerate(xs[:4]))
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" role="img" aria-labelledby="t-molde d-molde" class="diagram">
<title id="t-molde">Cada copia hace más probable la siguiente</title>
<desc id="d-molde">Un molde con un defecto, una muesca roja señalada, marca cada pieza que sale de él, y al final de la banda las piezas defectuosas ya son una pila: el patrón. Un atajo en el código es ese defecto: el agente lo toma como «cómo se hace aquí» y lo repite.</desc>
<style>
.m-papel{{fill:#fbf3e4}} .m-tinta{{fill:#3b2414;font:700 30px 'Atkinson Hyperlegible Next',system-ui,sans-serif}}
.m-txt{{fill:#3b2414;font:600 17px 'Atkinson Hyperlegible Next',system-ui,sans-serif}} .m-sm{{fill:#9a3412;font:600 14px 'Atkinson Hyperlegible Next',system-ui,sans-serif}}
.m-sub{{fill:#5c3a22;font:400 16px 'Atkinson Hyperlegible Next',system-ui,sans-serif}}
.m-acero{{fill:#8a94a6;stroke:#3b2414;stroke-width:2.5}} .m-cav{{fill:#5b6475;stroke:#3b2414;stroke-width:2}}
.m-placa{{fill:#d9c7a8;stroke:#3b2414;stroke-width:2.5}} .m-hueco{{fill:#fbf3e4;stroke:#3b2414;stroke-width:2}}
.m-def{{fill:#dc2626;stroke:#7f1d1d;stroke-width:2;stroke-linejoin:round}} .m-marca{{fill:none;stroke:#dc2626;stroke-width:3;stroke-dasharray:5 4}} .m-flecha{{fill:none;stroke:#c2410c;stroke-width:3;stroke-linecap:round;stroke-linejoin:round}}
.m-banda{{fill:#6b4a2f;stroke:#3b2414;stroke-width:2.5}} .m-rod{{fill:#c9b08a;stroke:#3b2414;stroke-width:2}}
.m-traz{{filter:url(#m-mano)}}
@keyframes m-sale{{from{{opacity:0;translate:-50px 0}}to{{opacity:1;translate:0 0}}}}
.m-pz{{animation:m-sale .6s ease-out both;animation-delay:calc(var(--i) * .6s + .3s)}}
@media (prefers-reduced-motion:reduce){{.m-pz{{animation:none}}}}
</style>
<defs><filter id="m-mano"><feTurbulence type="fractalNoise" baseFrequency="0.02" numOctaves="2" seed="7"/><feDisplacementMap in="SourceGraphic" scale="3"/></filter></defs>
<rect width="{W}" height="{H}" rx="14" class="m-papel"/>
<text x="40" y="58" class="m-tinta">cada copia hace más probable la siguiente</text>
<text x="40" y="90" class="m-sub">El agente aprende «cómo se hace aquí» leyendo el código. Un atajo en el molde sale en cada pieza.</text>
<g class="m-traz">
  <rect x="40" y="166" width="160" height="140" rx="10" class="m-acero"/>
  <rect x="68" y="206" width="104" height="76" rx="8" class="m-cav"/>
  <path d="M106 206 l14 22 l14 -22 z" class="m-def"/>
  <rect x="190" y="282" width="780" height="22" rx="11" class="m-banda"/>
  {"".join(f'<circle cx="{212 + k*58}" cy="293" r="7" class="m-rod"/>' for k in range(14))}
  {flechas}
  {piezas}
  {pila}
</g>
<text x="120" y="299" class="m-sm" text-anchor="middle" style="fill:#fbf3e4">el molde</text>
<circle cx="120" cy="214" r="24" class="m-marca"/>
<path d="M120 138 v46" class="m-flecha"/><path d="M113 176 l7 9 l7 -9" class="m-flecha"/>
<text x="120" y="128" class="m-sm" text-anchor="middle">el defecto</text>
{copias}
<text x="40" y="348" class="m-txt">un atajo «solo por esta vez»</text>
<text x="958" y="348" class="m-txt" text-anchor="end">el patrón de la casa</text>
<text x="958" y="380" class="m-sm" text-anchor="end">Idea: Lauren Tan, «All Code Is Slop (Except Mine)»</text>
</svg>
'''
    Path(out).mkdir(parents=True, exist_ok=True)
    (Path(out) / "molde.svg").write_text(svg)

ilustracion_molde(sys.argv[1])
