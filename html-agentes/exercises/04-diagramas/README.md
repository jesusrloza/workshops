# 04 · Diagramas e ilustraciones

> **Objetivo:** pedir dos tipos de dibujo: un diagrama de flujo con un panel de detalle al hacer clic (la vida de una conexión al servidor, con sus caminos de fallo) y una hoja de figuras SVG que se descargan sueltas para un README. Un script los mide en un navegador sin pantalla: ningún texto se sale de su forma, y cada figura funciona fuera de la página.

Un diagrama hecho por un agente casi siempre tiene el mismo defecto: un texto que no cabe en su caja. El agente coloca los textos calculando anchos a ojo, y no ve el resultado. Ya lo dijo en el 03: con los permisos de estos pedidos no puede abrir un navegador.

Así que aquí la regla es la de siempre en este taller: **lo que el agente no pudo comprobar, lo comprueba un script**. Con un diagrama, comprobarlo significa dibujarlo de verdad y medirlo.

## Antes de empezar

```console
$ bash exercises/04-diagramas/check.sh --pre
```

Necesitas el repo del 01 en `lab/luciernagas` y Chrome o Chromium: `revisar.py` lo usa sin pantalla para medir.

## Pasos

### Paso 1 — Qué se dibuja

Un diagrama de flujo sirve para un proceso con **decisiones**: algo que puede ir por un camino o por otro. Si el proceso son tres pasos en fila, una lista basta (lo dice la ficha del [catálogo](../../catalogo/index.html#p-diagrama), en «No lo uses si…»).

La vida de una conexión en `src/servidor.ts` sí tiene decisiones: ¿se acepta el WebSocket? ¿El mensaje es JSON válido? ¿El tick lanzó un error? Y tiene dos fallos con alcances muy distintos. Antes de pedirlo, lee `src/servidor.ts` (51 líneas) y apunta qué pasa en cada fallo.

### Paso 2 — El diagrama, con su panel

El prompt está en [`diagrama.txt`](diagrama.txt). Pide formas con significado, los fallos en otro color, una leyenda y un panel que se abre al hacer clic en cada paso. Las marcas describen el dibujo para que un script lo pueda medir:

```text
Marcas para revisarlo con un script:
- cada paso es un <g> con data-nodo (un identificador), data-tipo="proceso", "decision", "inicio" o "fin", y dentro su forma (rect, polygon, ellipse o circle) y su texto;
- los caminos de fallo llevan data-fallo;
- la leyenda lleva data-leyenda;
- el panel de cada paso es un elemento con data-detalle igual al data-nodo de su paso.
```

```console
$ cd lab/luciernagas
$ claude -p "$(cat ../../exercises/04-diagramas/diagrama.txt ../../material/estilo.txt)" --permission-mode acceptEdits --allowedTools "Read Glob Grep Write Bash(git log:*) Bash(git diff:*) Bash(git show:*)" --output-format json > ../diagrama.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD · \(.num_turns) turnos · \(.duration_ms/1000|round) s"' ../diagrama.json
1.05 USD · 17 turnos · 228 s
$ python3 ../../scripts/revisar.py diagrama salida/diagrama.html --repo . | tail -n 7
  ✔ 18 pasos marcados con data-nodo (5 o más)
  ✔ cada paso tiene data-tipo (proceso, decision, inicio o fin), con al menos una decisión
  ✔ los caminos de fallo están marcados (data-fallo)
  ✔ tiene leyenda (data-leyenda)
  ✔ cada paso tiene su panel de detalle (data-detalle igual a su data-nodo)
  ✔ ningún texto se sale de su forma (medido en Chrome)
  ✔ las 23 citas archivo:línea existen en el repo
```

La línea que importa es «medido en Chrome». `revisar.py` copia la página, le añade un script corto y la abre en Chrome sin pantalla. El script recorre cada `data-nodo`, pide al navegador la caja que ocupa su forma (`getBBox()`) y la de cada texto, y anota los textos que se salen. Es lo mismo que harías tú mirando el dibujo, pero con los 18 pasos y sin cansarte.

![El diagrama: la leyenda arriba, el flujo con la decisión «¿Acepta Bun el upgrade?» y su fallo en rojo, y el panel del paso elegido con su código](../../docs/assets/capturas/diagrama.png)

### Paso 3 — Rómpelo a propósito

Un check que siempre dice que sí no sirve de nada. Alarga el texto de un paso en una copia y vuelve a medir:

```console
$ sed 's|>El navegador pide /ws<|>El navegador pide /ws con un nombre larguísimo<|' salida/diagrama.html > ../trucado-diagrama.html
$ python3 ../../scripts/revisar.py diagrama ../trucado-diagrama.html --repo . | grep -A1 "forma"
  ✘ ningún texto se sale de su forma (medido en Chrome)
      fuera: pedir: «El navegador pide /ws con un n»
```

Dice qué paso (`pedir`) y qué texto se sale. Con eso, el arreglo se pide en una frase.

### Paso 4 — Lo que encontró al dibujar

Ahora lee la página y la respuesta (`jq -r .result ../diagrama.json`). Dibujar obligó al agente a seguir cada camino hasta el final, y al comparar con el incidente (`datos/incidente/`) encontró tres cosas:

> - **El parche no está en el repo.** El log dice que se ignoran los jugadores sin posición, pero `avanzar()` no lo hace, así que el servidor aún puede caerse.
> - **La causa sigue sin confirmar.** El código actual no explica la hipótesis de Ana (nombre de 17 o más caracteres y otra salida en el mismo tick).
> - **Las líneas del log no coinciden.** Señala `motor.ts:61`, que aquí es un comentario; quizá corría otra versión.

La tercera es la más fina: el log apunta a una línea que hoy es un comentario. En vez de inventar una explicación, el agente dijo que no coincide. Y en el diagrama, los dos fallos se ven con su alcance: un mensaje mal formado se descarta y la conexión sigue, pero un error en el tick termina el proceso y desconecta a todo el mundo.

### Paso 5 — Figuras que viajan solas

El diagrama vive en su página. Una figura para un README, en cambio, se descarga y se pega en otro sitio: tiene que funcionar **suelta**, sin la hoja de estilos de la página que la acompañaba. El prompt de [`figuras.txt`](figuras.txt) pide tres, con reglas de dibujo cerradas (trazos de 1.5 px, esquinas de 10 px, sin sombras):

```console
$ claude -p "$(cat ../../exercises/04-diagramas/figuras.txt ../../material/estilo.txt)" --permission-mode acceptEdits --allowedTools "Read Glob Grep Write Bash(git log:*) Bash(git diff:*) Bash(git show:*)" --output-format json > ../figuras.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD · \(.num_turns) turnos · \(.duration_ms/1000|round) s"' ../figuras.json
0.98 USD · 16 turnos · 196 s
$ python3 ../../scripts/revisar.py figuras salida/figuras.html | tail -n 3
  ✔ 3 figuras marcadas con data-figura (2 o más)
  ✔ cada figura funciona suelta: xmlns, viewBox, su propio <style> y sin variables de la página
  ✔ cada figura tiene su botón de descarga (data-descargar)
```

«Funciona suelta» quiere decir tres cosas que se comprueban sin navegador:

- el `<svg>` tiene `xmlns` y `viewBox`, que es lo mínimo para abrirlo como archivo;
- lleva su propio `<style>` dentro;
- no usa ninguna variable CSS (`var(--algo)`) que no esté definida dentro del propio SVG.

![La hoja de figuras: «El prado», con cuatro luciérnagas, ocho luces y Vega («tú») yendo hacia una, y su botón «Descargar SVG»](../../docs/assets/capturas/figuras.png)

El agente avisó de un detalle que la figura del marcador **no** debe prometer: la figura recuadra tu fila, pero el juego real no la resalta. Lo aclaró en el pie de la figura. Una ilustración también puede mentir, y esa es una forma fácil de que lo haga.

## Verifica

Desde la carpeta del taller:

```console
$ cd ../..
$ bash exercises/04-diagramas/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ **Una figura dependiente.** En una copia de `figuras.html`, cambia en la figura del prado un `var(--tinta)` por `var(--tinta-pagina)`, una variable que solo existiría en la página, y pasa `revisar.py figuras`. ¿Qué dice?
2. ⭐⭐ **Pídele que se mida.** Vuelve a pedir el diagrama, pero añade `Bash(google-chrome:*)` a `--allowedTools` y pídele que mida sus textos antes de terminar. ¿Cambia el costo? ¿Y el resultado?
3. ⭐⭐⭐ **Suelta de verdad.** El check de figuras mira el texto del SVG. Escribe uno que extraiga cada `<svg data-figura>` a un archivo `.svg` y lo abra en Chrome sin pantalla. ¿Se ve igual que en la página?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `no: prado (usa --tinta-pagina)`. La variable no está definida dentro del SVG: descargado, ese trazo sale negro o no sale.
- **2.** Más turnos y algo más de costo. A cambio, el agente arregla los textos que se salen antes de entregar, y tú lo compruebas con `revisar.py`.
- **3.** Con `re.findall` sobre el HTML y `google-chrome --headless=new --screenshot=fig.png fig.svg`. Compara las dos capturas.

</details>

Soluciones: las dos páginas de la prueba del taller, en [`solution/`](solution/README.md).

## Limpieza

No hace falta: el 05 sigue con este repo. La copia trucada está fuera del repo (`lab/trucado-diagrama.html`); bórrala si quieres.

## Resumen

| Pieza | Para qué |
|---|---|
| Diagrama de flujo con panel | Las decisiones y los fallos dibujados, y el código de cada paso a un clic |
| `data-nodo`, `data-tipo`, `data-fallo`, `data-leyenda`, `data-detalle` | Que un script sepa qué es cada parte del dibujo |
| `revisar.py diagrama` | Mide en Chrome sin pantalla que ningún texto se salga de su forma |
| Romperlo a propósito | Comprobar que el check falla cuando debe |
| Hoja de figuras | Ilustraciones que se descargan y funcionan sueltas |
| `revisar.py figuras` | `xmlns`, `viewBox`, su propio `<style>` y ninguna variable de fuera |
