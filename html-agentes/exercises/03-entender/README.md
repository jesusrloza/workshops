# 03 · Entender código

> **Objetivo:** pedirle al agente el mapa de un recorrido por el código (de la flecha que pulsa un jugador al marcador de todos) como una página: una idea central, un diagrama de cajas con el camino resaltado y la pila paso a paso, con el código plegable. Un script comprueba que cada archivo y cada rango de líneas citado existe de verdad.

Cuando llegas a un repo que no conoces, la pregunta casi nunca es «¿qué hace este archivo?», sino «¿cómo llega esto hasta aquí?». La respuesta cruza archivos, y a veces el navegador y el servidor, y tiene esperas que no se ven leyendo un archivo cada vez.

En texto, esa respuesta es una lista de rutas y números que tienes que ir abriendo una por una. En una página, el recorrido está dibujado, cada paso tiene su código a un clic, y las esperas se ven en el diagrama.

## Antes de empezar

```console
$ bash exercises/03-entender/check.sh --pre
```

Necesitas el repo del 01 en `lab/luciernagas`.

## Pasos

### Paso 1 — Tu hipótesis primero

Antes de pedir nada, intenta contestar tú, en dos minutos: cuando un jugador pulsa una flecha, ¿dónde se suma el punto, en el navegador o en el servidor? ¿Cuánto tarda en verse en las otras pantallas? Apunta tu respuesta. Igual que en el 02, la vas a comparar con la del agente.

```console
$ cd lab/luciernagas
$ wc -l public/index.html src/servidor.ts src/motor.ts
  66 public/index.html
  51 src/servidor.ts
  76 src/motor.ts
 193 total
```

Son menos de 200 líneas, pero repartidas en tres archivos y dos máquinas.

### Paso 2 — El mapa, como página

El prompt está en [`mapa.txt`](mapa.txt). Es la ficha «Mapa de un módulo» del [catálogo](../../catalogo/index.html#p-mapa), con dos añadidos: que señale dónde el tiempo no es inmediato y qué corre en cada máquina. Las marcas permiten comprobar las citas:

```text
Marcas para revisarlo con un script:
- cada caja del diagrama lleva data-caja y data-archivo con la ruta del archivo que representa;
- las flechas o cajas del camino principal llevan data-camino;
- cada paso del recorrido va en un elemento con data-paso="1", "2"… en orden, data-archivo con su ruta y data-lineas con el rango («12-20» o «12»), en la versión actual de main.
```

```console
$ claude -p "$(cat ../../exercises/03-entender/mapa.txt ../../material/estilo.txt)" --permission-mode acceptEdits --allowedTools "Read Glob Grep Write Bash(git log:*) Bash(git diff:*) Bash(git show:*)" --output-format json > ../mapa.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD · \(.num_turns) turnos · \(.duration_ms/1000|round) s"' ../mapa.json
1.19 USD · 26 turnos · 242 s
$ python3 ../../scripts/revisar.py mapa salida/mapa.html --repo . | tail -n 7
  ✔ 9 cajas en el diagrama (data-caja, 3 o más)
  ✔ el camino principal está marcado (data-camino)
  ✔ 12 pasos en el recorrido (data-paso, 4 o más)
  ✔ los pasos van 1, 2, 3… en orden
  ✔ cada paso cita un archivo y unas líneas que existen en main (data-archivo, data-lineas)
  ✔ cada archivo del recorrido tiene su caja en el diagrama
  ✔ las 1 citas archivo:línea existen en el repo
```

`revisar.py` abre cada archivo citado con `git show main:<ruta>` y comprueba que el rango cabe en él. Un paso que cita `src/motor.ts:90-95` en un archivo de 76 líneas es un paso inventado, y conviene saberlo antes de creérselo.

![El mapa: el navegador a la izquierda y el servidor a la derecha; el camino de la flecha al marcador en color, con «espera al reloj: 0–50 ms» entre la dirección y el reloj](../../docs/assets/capturas/mapa.png)

### Paso 3 — Comprueba un paso

Que la línea exista no quiere decir que el paso diga la verdad. Elige un paso y léelo junto al código. Por ejemplo, el 8, «La luz se convierte en punto», que cita `src/motor.ts:66-68`:

```console
$ sed -n 66,68p src/motor.ts
    const antes = p.luces.length;
    p.luces = p.luces.filter((l) => Math.hypot(l.x - j.x, l.y - j.y) > RADIO * 2);
    j.puntos += antes - p.luces.length;
```

Coincide: el punto se suma en el servidor, dentro del tick, cuando una luz queda a `RADIO * 2` (24 píxeles) o menos. El paso añade algo que no se ve a primera vista: si dos jugadores alcanzan la misma luz en el mismo salto, se la lleva quien entró antes en la partida, porque el bucle los recorre en ese orden. La idea central de la página lo dice en una frase: **la flecha viaja como dirección, no como punto**. El navegador solo le dice al servidor hacia dónde quiere ir el jugador. Quien decide si atrapó algo es el servidor, y todos los navegadores repintan lo que reciben.

Compara con tu hipótesis del paso 1. Y fíjate en la consecuencia que el agente sacó de las esperas:

> La dirección guardada espera entre 0 y 50 ms al siguiente salto. Si pulsar y soltar llegan entre dos saltos, ese toque se pierde.

Es verdad: `dirigir()` solo guarda la dirección, y si la tecla se suelta antes del siguiente tick, la dirección vuelve a cero sin que nadie se haya movido. Leyendo un archivo cada vez, eso no se ve. En el diagrama es la flecha punteada «espera al reloj: 0–50 ms».

### Paso 4 — Lo que el agente no vio

Lee el final de su respuesta (`jq -r .result ../mapa.json`):

> **No lo he visto en un navegador:** esta sesión no me permitió ejecutar Chrome ni scripts. Coloqué los textos del diagrama calculando su ancho, así que échale un vistazo en claro, en oscuro y en móvil.

Es honesto, y tiene una consecuencia: con los permisos de este pedido (`Read Glob Grep Write` y `git` de solo lectura), el agente **no puede mirar su propia página**. Si la quieres comprobada, la compruebas tú o la comprueba un script. En el 04 vas a medir con un navegador lo que el agente solo pudo calcular.

## Verifica

Desde la carpeta del taller:

```console
$ cd ../..
$ bash exercises/03-entender/check.sh
```

El check pasa `revisar.py mapa` y comprueba que el recorrido pasa por los tres sitios del viaje: `public/index.html`, `src/servidor.ts` y `src/motor.ts`.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ **Un paso inventado.** Cambia a mano el `data-lineas` de un paso a `90-95` y pasa `revisar.py`. ¿Qué dice?
2. ⭐⭐ **Otro viaje.** Pide el mapa de qué pasa cuando un jugador cierra la pestaña. ¿Cuántos pasos salen? ¿Aparece `salir()`?
3. ⭐⭐⭐ **El mapa envejece.** El mapa cita líneas de `main` en un commit concreto. Escribe una comprobación que avise cuando un archivo citado cambió después del commit en que se hizo el mapa. ¿Qué marca le pedirías al agente para saber ese commit?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `no existen: src/motor.ts:90-95` (o el archivo que hayas tocado).
- **2.** Pocos pasos: `close` en `src/servidor.ts` y `salir()` en `src/motor.ts`. Que el mapa sea corto también es información.
- **3.** Pide `data-commit` con el hash de `git rev-parse HEAD`. Después, `git diff --name-only <commit> HEAD` y cruza con los `data-archivo`.

</details>

Solución: la página de la prueba del taller, en [`solution/`](solution/README.md).

## Limpieza

No hace falta: el 04 sigue con este repo.

## Resumen

| Pieza | Para qué |
|---|---|
| Mapa como página | El recorrido dibujado, con el camino en color y las esperas a la vista |
| `data-caja`, `data-camino` | Que el diagrama diga qué archivo es cada caja y cuál es el camino |
| `data-paso`, `data-archivo`, `data-lineas` | Que un script compruebe que cada paso cita líneas que existen |
| Comprobar un paso a mano | Que la línea exista no basta: hay que leerla |
| Tu hipótesis primero | Para juzgar al agente, no solo creerle |
