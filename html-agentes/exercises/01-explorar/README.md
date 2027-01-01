# 01 · Explorar opciones

> **Objetivo:** pedirle al agente varias formas de resolver un ticket, lado a lado y con las mismas cifras, y después el plan del enfoque elegido. Todo como páginas que revisa un script antes de que las leas tú.

Antes de escribir código, conviene ver las opciones. En texto, tres enfoques salen uno debajo de otro, cada uno con su bloque de código, y la tabla que los compara llega al final, cuando ya olvidaste los números del primero. En una página, los tres están en columnas iguales y las cifras quedan a la misma altura.

Vas a pedir lo mismo dos veces, en texto y como página, para notar la diferencia. Después pedirás el plan del enfoque recomendado.

## Antes de empezar

```console
$ bash exercises/01-explorar/check.sh --pre
```

Necesitas un agente de código. Los comandos usan `claude -p` (Claude Code sin sesión interactiva); con otro agente, pega el mismo prompt en su sesión.

## Pasos

### Paso 1 — El repo de práctica

Es Luciérnagas, un juego multijugador pequeño en TypeScript, con una semana de historia inventada: tickets, un incidente, notas del equipo y una rama `podio` con un cambio para revisar en el 02. Viene empaquetado en un *bundle* de git:

```console
$ git clone -q material/luciernagas.bundle lab/luciernagas
$ cd lab/luciernagas
$ git branch -q podio origin/podio
$ git log --oneline --all | head -n 4
957d043 Podio: los 3 mejores calculados en el motor y medallas en el marcador
23e5356 Nota sobre el incidente en el servidor
7f6e2f5 Incidente del miércoles: log y notas del canal
072ab97 Tickets, flags y referencia del limitador para planear la semana
$ grep "#16" datos/tickets.md
- #16 Limitar mensajes por segundo de cada jugador — seguridad, servidor
```

El ticket #16 es el problema de hoy: un jugador puede mandar mensajes sin límite, y cada uno cambia su dirección en el servidor. Hay varias formas razonables de limitarlo, así que es un buen caso para explorar.

### Paso 2 — Primero, en texto

El pedido de siempre, sin decir nada del formato:

```console
$ claude -p "Muéstrame tres formas distintas de resolver el ticket #16 («Limitar mensajes por segundo de cada jugador») en este repo. Para cada una: el código mínimo, pros y contras, y las mismas cifras para comparar (líneas nuevas, facilidad de prueba, memoria por jugador). Termina con tu recomendación y por qué. Mira referencia/limitador.py antes de proponer." --allowedTools "Read Glob Grep" > ../enfoques.md
$ wc -l -w ../enfoques.md
 103  723 ../enfoques.md
```

```anatomia
claude -p "…" --allowedTools "Read Glob Grep" > ../enfoques.md
-p "…" → una sola petición, sin sesión interactiva: responde y termina
--allowedTools "Read Glob Grep" → solo puede leer y buscar en el repo; no escribe ni ejecuta nada
> ../enfoques.md → la respuesta va a un archivo fuera del repo, para leerla con calma
```

Ábrelo con tu editor. El contenido es bueno: el agente leyó la referencia, propuso una cubeta de fichas, un contador por segundo y «el último mensaje por tick», y avisó de un riesgo que no estaba en el ticket (si se descarta el `keyup`, la luciérnaga sigue andando sola). Pero fíjate **dónde** está la comparación:

```console
$ grep -n "^| Líneas" ../enfoques.md
89:| Líneas nuevas, sin pruebas | ~29 y 2 modificadas | 4 y 2 modificadas | 7 y 6 movidas |
```

En la línea 89 de 103, después de tres bloques de código. Para comparar, lees todo y vuelves arriba.

### Paso 3 — El mismo pedido, como página

El prompt está en [`enfoques.txt`](enfoques.txt). Tiene tres partes: el pedido (casi el mismo del paso 2, más «lado a lado en un solo archivo HTML»), las **marcas** para revisarlo con un script y dónde guardarlo. Al final se le añade el bloque de estilo del taller ([`material/estilo.txt`](../../material/estilo.txt)):

```text
Marcas para revisarlo con un script:
- cada enfoque va en un elemento con data-enfoque="nombre-corto";
- dentro de cada enfoque, cada cifra va en un elemento con data-criterio="lineas", data-criterio="pruebas" y data-criterio="memoria" (los mismos tres en todos);
- el enfoque recomendado lleva además data-recomendado;
- cuando cites código que ya existe, escribe la ruta y la línea dentro de <code>, así: src/servidor.ts:12.
```

Las marcas son atributos `data-*`: el navegador no los muestra, pero un script sí los lee. Pídelo:

```console
$ claude -p "$(cat ../../exercises/01-explorar/enfoques.txt ../../material/estilo.txt)" --permission-mode acceptEdits --allowedTools "Read Glob Grep Write Bash(git log:*) Bash(git diff:*) Bash(git show:*)" --output-format json > ../enfoques.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD · \(.num_turns) turnos · \(.duration_ms/1000|round) s"' ../enfoques.json
0.9 USD · 28 turnos · 185 s
```

```anatomia
claude -p "$(cat enfoques.txt estilo.txt)" --permission-mode acceptEdits --allowedTools "…Write…" --output-format json
"$(cat enfoques.txt estilo.txt)" → el prompt sale de dos archivos: el pedido con sus marcas y el bloque de estilo
--permission-mode acceptEdits → puede crear el archivo sin preguntarte (en -p no hay a quién preguntar)
--allowedTools "…Write…" → leer, buscar, escribir y consultar git (log, diff, show); nada más
--output-format json → además del resultado, el costo, los turnos y la duración
```

El doble que en texto (0.51 USD), porque lee más y escribe más. A cambio:

![Los tres enfoques en columnas iguales, con las mismas tres cifras a la misma altura y el recomendado marcado con el color de acento](../../docs/assets/capturas/enfoques.png)

Ábrelo en el navegador (`xdg-open salida/enfoques.html`). Las tres columnas tienen las mismas filas, el recomendado está marcado y cada afirmación sobre el código lleva su `archivo:línea`.

### Paso 4 — Revisar sin leer

Antes de leerlo, deja que el script compruebe lo mecánico:

```console
$ python3 ../../scripts/revisar.py enfoques salida/enfoques.html --repo .
Lo común (salida/enfoques.html)
  ✔ abre sin red: ningún recurso externo
  ✔ tiene modo oscuro (prefers-color-scheme)
  ✔ ningún texto de menos de 11 px
  ✔ pesa 19 KB (menos de 600 KB)
Enfoques
  ✔ 3 enfoques marcados con data-enfoque (de 2 a 4)
  ✔ cada enfoque tiene los mismos criterios (data-criterio, 3 o más): se pueden comparar
  ✔ uno solo lleva data-recomendado
  ✔ las 16 citas archivo:línea existen en el repo
```

La última línea es la importante: el agente citó 16 veces el código con `archivo:línea`, y las 16 existen. Una cita inventada no se nota al leer y el script la encuentra al momento. Compruébalo con una copia trucada:

```console
$ sed 's#<code>src/motor.ts:#<code>src/motor.ts:9#' salida/enfoques.html > ../trucado.html
$ python3 ../../scripts/revisar.py enfoques ../trucado.html --repo . | tail -n 2
  ✘ las 16 citas archivo:línea existen en el repo
      no existen: src/motor.ts:964
```

Ahora sí, lee la página con lo que solo tú puedes juzgar: ¿los tres enfoques son de verdad distintos? ¿Las cifras son razonables? ¿Estás de acuerdo con la recomendación?

### Paso 5 — Del enfoque al plan

El plan es lo que le pasas a quien implementa (otra persona o el agente en otra sesión). El prompt, en [`plan.txt`](plan.txt), empieza leyendo la página anterior y pide **hitos que se puedan revisar por separado**, cada uno con la prueba o el comando que demuestra que está hecho:

```text
Marcas para revisarlo con un script:
- cada hito va en un elemento con data-hito="1", data-hito="2"…;
- dentro de cada hito, cómo se comprueba que está hecho (una prueba o un comando) va en un elemento con data-verifica;
- cada fila de la tabla de riesgos lleva data-riesgo;
```

```console
$ claude -p "$(cat ../../exercises/01-explorar/plan.txt ../../material/estilo.txt)" --permission-mode acceptEdits --allowedTools "Read Glob Grep Write Bash(git log:*) Bash(git diff:*) Bash(git show:*)" --output-format json > ../plan.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD · \(.num_turns) turnos · \(.duration_ms/1000|round) s"' ../plan.json
1.02 USD · 27 turnos · 187 s
$ python3 ../../scripts/revisar.py plan salida/plan.html --repo . | tail -n 5
Plan
  ✔ 4 hitos marcados con data-hito (3 o más)
  ✔ cada hito dice cómo se verifica (data-verifica dentro)
  ✔ al menos 2 riesgos marcados con data-riesgo
  ✔ las 20 citas archivo:línea existen en el repo
```

![El plan: cifras arriba, los cuatro hitos en una línea de tiempo con su forma de comprobarlo, el flujo de un mensaje y la tabla de riesgos](../../docs/assets/capturas/plan.png)

Que cada hito diga cómo se comprueba es lo que hace útil el plan para un agente: sabe cuándo terminó cada parte sin preguntarte.

## Verifica

Desde la carpeta del taller:

```console
$ cd ../..
$ bash exercises/01-explorar/check.sh
```

El check pasa `revisar.py` por las dos páginas y comprueba que el plan parte del enfoque que la primera recomendó.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ **Otro ticket.** Repite el paso 3 con el #14 (salas: varias partidas a la vez). ¿Cambian los criterios que conviene comparar? Cámbialos en el prompt y en las marcas.
2. ⭐⭐ **Direcciones visuales.** Usa la ficha «Direcciones visuales» del [catálogo](../../catalogo/index.html#p-direcciones) para el #25 (tema claro). ¿Qué marca pedirías para comprobar que cada variante usa los mismos datos?
3. ⭐⭐⭐ **Una revisión nueva.** Añade a `revisar.py` una comprobación para el plan: que cada `data-verifica` contenga algo que se pueda ejecutar (`bun test`, un `curl`, un nombre de prueba). Pruébala con una copia trucada.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Para salas importan otras cosas: cuánto cambia el motor, si el cliente necesita una pantalla nueva, cómo se prueba con dos partidas a la vez.
- **2.** Por ejemplo, `data-variante` en cada una y `data-dato` en cada valor mostrado: el script compara que todas muestren los mismos `data-dato`.
- **3.** Busca los elementos con `data-verifica` como hace `plan()` con `data-hito`, y aplica una expresión regular a su texto.

</details>

Soluciones: las dos páginas que produjo el agente en la prueba del taller, en [`solution/`](solution/README.md).

## Limpieza

No hace falta: el 02 sigue con este repo.

## Resumen

| Pieza | Para qué |
|---|---|
| El pedido en texto | Bueno para leer en orden; la comparación queda al final |
| «lado a lado en un solo archivo HTML» | Columnas iguales y cifras a la misma altura |
| Marcas `data-*` en el prompt | Que un script compruebe lo mecánico antes de que leas |
| `archivo:línea` dentro de `<code>` | Cada afirmación sobre el código, con su fuente comprobable |
| `revisar.py enfoques` / `plan` | Comparables, hitos verificables, citas que existen |
| `--output-format json` | El costo y los turnos de cada pedido |
