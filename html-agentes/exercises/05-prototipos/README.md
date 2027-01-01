# 05 · Prototipos y animación

> **Objetivo:** pedir dos prototipos desechables antes de tocar el código del juego. Uno es un sandbox para afinar la animación de atrapar una luz. El otro es la pantalla para entrar a la partida, que tiene que poder usarse con el teclado y explicar qué decidió, qué dejó fuera y qué pregunta. Un script reproduce la animación en Chrome sin pantalla, con y sin movimiento reducido.

Una animación o una pantalla nueva se discuten mal en texto. «Que el +1 suba con un pequeño rebote» significa algo distinto para cada persona. Con el prototipo delante, se señala y se elige: este easing, esta duración.

Un prototipo desechable sirve además para otra cosa: obliga al agente a decidir. Esas decisiones son lo que de verdad hay que discutir antes de programar, y el prototipo las deja a la vista.

## Antes de empezar

```console
$ bash exercises/05-prototipos/check.sh --pre
```

Necesitas el repo del 01 en `lab/luciernagas` y Chrome o Chromium.

## Pasos

### Paso 1 — Desechable quiere decir que no toca el juego

Los dos pedidos de este módulo escriben **solo** en `salida/`. El check comprueba al final que `public/` y `src/` siguen como estaban:

```console
$ cd lab/luciernagas
$ git status --short public src
```

Si no sale nada, empiezas limpio. Un prototipo que «ya de paso» cambia el juego deja de ser desechable: tendrías que revisar ese cambio como cualquier otro.

### Paso 2 — El sandbox de la animación

El prompt está en [`animacion.txt`](animacion.txt). Es la ficha «Sandbox de animación» del [catálogo](../../catalogo/index.html#p-animacion), aplicada al momento de atrapar una luz:

```text
Marcas para revisarlo con un script:
- el elemento que se pulsa para reproducir lleva data-reproducir;
- cada opción de easing lleva data-ease con su nombre;
- el bloque con el CSS final lleva data-css-final.
```

```console
$ claude -p "$(cat ../../exercises/05-prototipos/animacion.txt ../../material/estilo.txt)" --permission-mode acceptEdits --allowedTools "Read Glob Grep Write Bash(git log:*) Bash(git diff:*) Bash(git show:*)" --output-format json > ../animacion.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD · \(.num_turns) turnos · \(.duration_ms/1000|round) s"' ../animacion.json
0.58 USD · 12 turnos · 119 s
$ python3 ../../scripts/revisar.py animacion salida/animacion.html | tail -n 4
  ✔ 3 opciones de easing (data-ease, 3 o más)
  ✔ trae el CSS final para copiar (data-css-final)
  ✔ al pulsar data-reproducir, algo se mueve (3 animaciones con movimiento)
  ✔ con movimiento reducido, nada se desplaza ni crece (prefers-reduced-motion, medido en Chrome)
```

Las dos últimas líneas salen de Chrome. `revisar.py` abre la página dos veces:

1. **Normal:** pulsa `data-reproducir` y cuenta las animaciones en marcha que mueven algo (`transform`, `translate`, `scale`…). Tiene que haber al menos una.
2. **Con `--force-prefers-reduced-motion`:** lo mismo, como si el sistema pidiera menos movimiento. Ahora tiene que haber cero. Puede cambiar la opacidad o el color, pero nada se desplaza ni crece.

![El sandbox: la luz sobre el prado oscuro con el marcador «luciérnaga-7 · 4» arriba, y los ajustes de easing debajo](../../docs/assets/capturas/animacion.png)

Ábrela y juega con el easing. El agente avisó de un detalle: el resorte usa `linear()` de CSS, que los navegadores anteriores a 2023 no entienden.

### Paso 3 — Rómpelo a propósito

El movimiento reducido es lo primero que se pierde cuando alguien «limpia» un CSS. Desactiva el bloque en una copia y vuelve a medir:

```console
$ sed 's/@media (prefers-reduced-motion: reduce) {$/@media (max-width: 1px) {/' salida/animacion.html > ../trucado-animacion.html
$ python3 ../../scripts/revisar.py animacion ../trucado-animacion.html | tail -n 2
  ✘ con movimiento reducido, nada se desplaza ni crece (prefers-reduced-motion, medido en Chrome)
      con movimiento reducido: {'boton': True, 'total': 4, 'mueven': 3}
```

Las mismas 3 animaciones que se movían antes se mueven ahora también con movimiento reducido. Leyendo el CSS no lo notarías. Mirando la página, tampoco, salvo que cambies el ajuste del sistema.

### Paso 4 — El prototipo de la pantalla para entrar

Hoy se entra al juego con `?nombre=` en la dirección, y el color lo pone el servidor. El ticket #13 de `datos/tickets.md` pide elegirlo:

```console
$ grep 13 datos/tickets.md
- #13 Elegir color al entrar — mejora, cliente
```

El prompt de [`prototipo.txt`](prototipo.txt) es la ficha «Prototipo para hacer clic»: sin librerías, que se pueda usar solo con el teclado, y que diga debajo qué decidió, qué dejó fuera y qué pregunta, **mirando qué acepta hoy el servidor**.

```console
$ claude -p "$(cat ../../exercises/05-prototipos/prototipo.txt ../../material/estilo.txt)" --permission-mode acceptEdits --allowedTools "Read Glob Grep Write Bash(git log:*) Bash(git diff:*) Bash(git show:*)" --output-format json > ../prototipo.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD · \(.num_turns) turnos · \(.duration_ms/1000|round) s"' ../prototipo.json
0.89 USD · 26 turnos · 168 s
$ python3 ../../scripts/revisar.py prototipo salida/prototipo.html --repo . | tail -n 7
  ✔ sin librerías: ningún script externo ni import
  ✔ el botón para entrar es un <button> al que llega el teclado (data-entrar)
  ✔ cada campo (1) tiene su etiqueta
  ✔ 7 decisiones de diseño a la vista (data-decision, 3 o más)
  ✔ dice lo que dejó fuera (5, data-fuera)
  ✔ 5 preguntas abiertas (data-pregunta, 2 o más)
  ✔ las 6 citas archivo:línea existen en el repo
```

![La pantalla para entrar: el campo «Tu nombre», ocho colores con su nombre escrito, la vista previa sobre el prado oscuro y el botón «Entrar a la partida»](../../docs/assets/capturas/prototipo.png)

Pruébala sin ratón: escribe un nombre, `Tab` hasta los colores, flechas para cambiar e `Intro` para entrar. No se conecta a nada: al entrar, enseña la petición que enviaría.

### Paso 5 — Lo que el prototipo destapó

Lee la respuesta (`jq -r .result ../prototipo.json`). Para decidir qué hacer con el color tuvo que mirar el servidor, y encontró esto:

> **Color:** todavía no se puede elegir. Lo asigna `src/motor.ts:42` según cuántos jugadores haya. El ticket #13 dice «cliente», pero también hay que cambiar el servidor y el motor.

Compruébalo:

```console
$ sed -n 42p src/motor.ts
    color: COLORES[p.jugadores.size % COLORES.length],
```

El ticket estaba mal clasificado. Quien lo hubiera cogido como «solo cliente» habría hecho una pantalla bonita que no cambia nada. Y la primera decisión de la página (D1, «No se conecta hasta que pulsas Entrar») sale de otro detalle real: hoy `index.html` se conecta al cargar, así que mientras escribes el nombre tu luciérnaga ya estaría en el prado, y las letras W, A, S y D la moverían.

Las 5 preguntas abiertas terminan cada una con una propuesta. Las dos primeras son las que hay que contestar antes de programar:

- ¿Cómo le llega el color al servidor y qué hace si no es válido?
- ¿Pueden dos jugadores llevar el mismo color?

Contestarlas es tu trabajo, no el del agente. Por eso el prompt pide `data-pregunta`: que las preguntas no se pierdan dentro de un párrafo.

## Verifica

Desde la carpeta del taller:

```console
$ cd ../..
$ bash exercises/05-prototipos/check.sh
```

El check pasa los dos modos de `revisar.py` y comprueba que `public/` y `src/` no cambiaron.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ **Otro descuido.** En una copia de `animacion.html`, borra solo la línea `.suma { transform: translateY(var(--subida)); }` del bloque de movimiento reducido. ¿Lo detecta `revisar.py`? ¿Por qué sí o por qué no?
2. ⭐⭐ **Del prototipo al pedido.** Contesta las dos primeras preguntas abiertas y escribe el prompt para la versión real del ticket #13: cita las decisiones (D1…D7) que aceptas y las que cambias.
3. ⭐⭐⭐ **El teclado, medido.** `revisar.py prototipo` comprueba que el botón es un `<button>`, pero no recorre la pantalla con `Tab`. Escribe una comprobación que lo haga en Chrome sin pantalla y anote, en orden, a qué elemento llega cada `Tab`.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Esa línea no anima nada: coloca el «+1» ya arriba. Sin ella, el «+1» aparece en su sitio de partida, y eso no es movimiento. `revisar.py` sigue en verde: mide animaciones, no posiciones. Un check dice lo que comprueba, y nada más.
- **2.** Lo importante es que el prompt nombre las decisiones: «mantén D1 y D6; cambia D5: el primer color, el siguiente libre».
- **3.** Un `<script>` como el de `revisar.py` que llame a `focus()` sobre el primer elemento y recorra los que pueden recibir foco en orden. O, más fiel, Chrome con `--remote-debugging-port` y eventos de teclado de verdad.

</details>

Soluciones: las dos páginas de la prueba del taller, en [`solution/`](solution/README.md).

## Limpieza

Las copias trucadas están fuera del repo (`lab/trucado-*.html`); bórralas si quieres. El 06 sigue con este repo.

## Resumen

| Pieza | Para qué |
|---|---|
| Prototipo desechable | Discutir una pantalla o una animación con algo delante, sin tocar el juego |
| Sandbox de animación | Easing y duraciones intercambiables, y el CSS final para copiar |
| `revisar.py animacion` | Reproduce en Chrome con y sin `prefers-reduced-motion` |
| `data-decision`, `data-fuera`, `data-pregunta` | Que lo que el agente decidió por ti quede a la vista |
| Mirar el servidor antes de prototipar | El ticket #13 decía «cliente» y también hacía falta el servidor |
