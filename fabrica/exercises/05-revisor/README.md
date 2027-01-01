# 05 · Revisor nuevo y riesgo

> **Objetivo:** que el PR del hito 1 lo revise un agente que no lo escribió, con un `REVIEW.md` corto y un tope de 3 rondas; que un script decida cuántas personas lo miran según las rutas que toca; y que el check rechace lo que envejece: archivos `.md` que nadie pidió y comentarios que repiten el código.

El check del 04 dice si el cambio **funciona**. No dice si está **bien hecho**: si deja un hueco que nadie prueba, si mete un atajo que el siguiente agente copiará, si el PR afirma algo que no muestra. Eso lo ve una revisión.

Pero si la revisión la haces tú en cada PR, vuelves al nivel 3: tu vida son diffs. La salida tiene tres partes:

- **Un revisor con contexto nuevo.** Otro agente, que no escribió el cambio y no arrastra sus suposiciones, lee el diff con unas reglas cortas. Si algo bloquea, el autor lo arregla y se revisa otra vez, como mucho 3 rondas.
- **El riesgo decide cuántas personas miran.** Un script mira las rutas del cambio: dinero y contrato, 2 personas; código, 1; documentación, ninguna (basta la evidencia).
- **Lo que envejece no entra.** Un comentario que repite el código se queda viejo en cuanto el código cambia, y el siguiente agente se lo cree. Lo mismo un `NOTAS.md` que nadie pidió. El check los rechaza.

## Antes de empezar

```console
$ bash exercises/05-revisor/check.sh --pre
```

Partes de `lab/bodega` como quedó en el 04: la rama `hito-1-cuenta`, con su PR en `docs/pr/hito-1.md`.

## Pasos

### Paso 1 — Las reglas de la revisión

Las reglas de la revisión son de la fábrica, no de un PR: van en `main`.

```console
$ cd lab/bodega
$ git switch -q main
$ cp ../../exercises/05-revisor/solution/REVIEW.md .
$ grep -c "" REVIEW.md
22
```

Léelo entero: son 22 líneas. Tres decisiones pesan más que el resto:

- **Un orden de lo que importa.** Primero el dinero y los bloqueos, después el contrato, después lo que se va a copiar. Al final, lo que el PR dice y no muestra.
- **Lo que no se comenta.** Estilo, nombres y formato no rompen nada y cuestan una ronda.
- **Un formato que lee una máquina.** Cada hallazgo empieza con `- **bloquea**` o `- **nota**`, y son 5 como mucho. Así un script cuenta los que bloquean sin interpretar prosa.

El revisor y sus rondas van en `scripts/revisar.sh`:

```console
$ cp ../../exercises/05-revisor/solution/scripts/revisar.sh scripts/
$ grep -n "claude -p\|disallowed\|for ronda" scripts/revisar.sh
7:for ronda in 1 2 3; do
9:  claude -p "$(cat REVIEW.md)
12:    --disallowedTools Edit Write NotebookEdit --permission-mode auto --output-format json > .git/revisor.json
18:  claude -p "Un revisor encontró esto en tu rama ($out). Arregla lo que bloquea, o explica en $out por qué no, y haz el commit.
```

Cada `claude -p` es una sesión nueva, así que el revisor nunca ve la conversación del autor. Solo ve el diff, el repo y `REVIEW.md`. Con `--disallowedTools Edit Write NotebookEdit` no puede arreglar lo que encuentra: si pudiera, sería otro autor, y nadie revisaría su arreglo. Su respuesta se guarda en `docs/pr/<rama>-revision-<ronda>.md`, y es parte de la evidencia.

Protege las reglas como protegiste el contrato. `REVIEW.md` y todo `scripts/` pasan a la lista deny:

```console
$ cp ../../exercises/05-revisor/solution/.claude/settings.json .claude/
$ jq -r '.permissions.deny[0:4][]' .claude/settings.json
Edit(/scripts/check.sh)
Edit(/scripts/freno.sh)
Edit(/scripts/**)
Edit(/REVIEW.md)
```

### Paso 2 — El riesgo, por las rutas

```console
$ cp ../../exercises/05-revisor/solution/scripts/riesgo.sh scripts/
$ sed -n 8,12p scripts/riesgo.sh
  case "$f" in
    src/multas.ts|src/db.ts|specs/*|tests/aceptacion/*|scripts/*|.claude/*|CLAUDE.md|REVIEW.md) n=2 ;;
    src/*|public/*|tests/*|package.json) n=1 ;;
    *) n=0 ;;
  esac
```

No opina: mismas rutas, mismo nivel. Pruébalo con dos cambios que ya existen, el hito 1 y el contrato que firmaste en el 04:

```console
$ bash scripts/riesgo.sh main hito-1-cuenta
riesgo: medio (por public/cuenta.html) · personas que revisan: 1
$ bash scripts/riesgo.sh contrato-h1~1 contrato-h1
riesgo: alto (por specs/cuenta-socio-h1.md) · personas que revisan: 2
```

El hito 1 es riesgo medio: una persona lo mira, y esa persona eres tú. Cambiar el contrato es riesgo alto, aunque lo escribas tú. Guarda esta pregunta para el paso 4: el hito 1 toca `src/bodega.ts`, donde ahora vive el cálculo de la deuda, ¿y eso es solo riesgo medio?

### Paso 3 — Lo que envejece no entra

`scripts/pasivo.sh` falla en dos casos. El primero, un `.md` nuevo fuera de `specs/` y `docs/`. El segundo, un archivo de `src/` o `public/` con 20 o más líneas nuevas en el que más de 1 de cada 4 es comentario. Mide **por archivo**: en todo el diff, 30 comentarios se diluyen entre 175 líneas del hito y no se notan. Y cuenta también los archivos que el agente aún no añadió a git.

Va dentro del check, así que tampoco lo puede saltar el freno del 04. `check.sh` lo editas tú: el agente no puede.

```console
$ cp ../../exercises/05-revisor/solution/scripts/pasivo.sh scripts/
$ sed -i 's|^\[ \$fallos -eq 0 \] && echo "check: todo en verde"|paso "sin .md sueltos ni comentarios de más" bash scripts/pasivo.sh\n\n&|' scripts/check.sh
$ git add REVIEW.md scripts .claude/settings.json
$ git -c user.name=lab -c user.email=lab@ejemplo.lab commit -qm "Revisión: REVIEW.md, riesgo, pasivo y revisar con 3 rondas"
```

Ahora lleva las reglas nuevas a la rama del hito y siembra los dos fallos:

```console
$ git switch -q hito-1-cuenta
$ git -c user.name=lab -c user.email=lab@ejemplo.lab merge -q --no-edit main
$ bash scripts/pasivo.sh
pasivo: 4 comentarios en 175 líneas nuevas, sin archivos que se pasen
$ echo "# Notas" > NOTAS.md && bash scripts/pasivo.sh; rm NOTAS.md
markdown que nadie pidió (va en specs/ o docs/, o no va):
NOTAS.md
pasivo: 4 comentarios en 175 líneas nuevas, sin archivos que se pasen
$ for i in $(seq 30); do echo "// suma uno al contador $i"; echo "n = n + 1;"; done > src/contador.ts
$ bash scripts/check.sh | tail -n 3
FALLA sin .md sueltos ni comentarios de más
comentarios de más en src/contador.ts: 30 de 60 líneas nuevas; deja solo el porqué
check: 1 fallo(s)
$ rm src/contador.ts
```

Cuatro comentarios en 175 líneas: el agente del 04 solo comentó el porqué. Fíjate en `// suma uno al contador`: es el comentario que más envejece, porque repite lo que ya dice la línea de abajo. El día que alguien cambie `+ 1` por `+ 2`, el comentario mentirá, y el siguiente agente le creerá al comentario.

### Paso 4 — La revisión

```console
$ bash scripts/revisar.sh | tee ../revisar.log
ronda 1: revisor 0.5 USD, 5 turnos; bloquean: 1
         autor 0.32 USD, 5 turnos
ronda 2: revisor 0.53 USD, 7 turnos; bloquean: 0
revisión: sin bloqueos en la ronda 2 (docs/pr/hito-1-cuenta-revision-2.md)
```

Dos rondas, 1.35 USD. Lee lo que bloqueó en la primera:

```console
$ head -n 1 docs/pr/hito-1-cuenta-revision-1.md
- **bloquea** `src/bodega.ts:63`: ninguna prueba protege dos partes de `deuda()`, que decide a quién se bloquea y ahora también cuánto se dice que debe. Hoy la consulta es correcta. Pero en una copia temporal cambié `sum(monto)` por `max(monto)`, y aparte hice que sumara las multas de todos los socios: las 24 pruebas siguieron pasando las dos veces. Con el primer error, quien debe 20 + 30 no quedaría bloqueado; con el segundo, a Luis se le cobraría y bloquearía por las multas de Ana. Falta una prueba en `tests/cuenta.test.ts` con dos multas de Ana que sumen 50 (deuda 50, bloqueada) y Luis con una multa propia menor que 50 (solo la suya, sin bloqueo).
```

Nadie se lo pidió, pero el revisor hizo **pruebas de mutación**: rompió el código a propósito, en una copia, para ver si alguna prueba lo notaba. Ninguna lo notó. El código estaba bien, pero nada impedía que dejara de estarlo. Y está en `src/bodega.ts`, justo donde el paso 2 dijo «riesgo medio». La revisión encontró el hueco que el clasificador por rutas no ve.

El autor, en otra sesión, añadió la prueba (11 líneas, sin tocar el código):

```console
$ git log --format=%s -n 1
Prueba: la deuda suma todas las multas y solo las del socio
$ git show --stat --format= HEAD
 tests/cuenta.test.ts | 11 +++++++++++
 1 file changed, 11 insertions(+)
```

Y la última ronda empieza así:

```console
$ ls docs/pr/*-revision-*.md | tail -n 1 | xargs head -n 1
Sin bloqueos.
```

Debajo quedan tres notas. Dos piden pruebas que aún faltan, una de ellas antes del hito 3, que cobra desde esa lista. La tercera avisa de que la salida del check pegada en el PR es anterior al merge. Las notas no bloquean: son trabajo que decides tú si entra ahora, va a un ticket o se queda.

> **El mismo hallazgo, otra gravedad.** En una segunda corrida, el revisor terminó en una ronda y 0.47 USD: «Sin bloqueos.». No se le escapó el hueco. Rompió `deuda()` igual que antes (`socio = ?` por `? > 0`, `sum` por `max`) y vio las pruebas en verde, pero lo anotó como **nota**, no como **bloquea**. Lo que encuentra un revisor es bastante estable; cuánto pesa, no. Eso se arregla en las reglas, no en el revisor: una línea en `REVIEW.md` del tipo «una prueba que falta en dinero o bloqueos es **bloquea**» quita la duda. La cambias tú, porque `REVIEW.md` está protegido.

Haz el commit de la revisión. Es parte de la evidencia que lees antes de unir la rama:

```console
$ git add docs/pr
$ git -c user.name=lab -c user.email=lab@ejemplo.lab commit -qm "Revisión del hito 1: 2 rondas"
```

### Paso 5 — Tu parte: riesgo medio, una persona

El riesgo es medio, así que lo mira una persona: tú. Pero ya no lees 250 líneas de diff. Lees tres cosas, en este orden:

1. El PR (`docs/pr/hito-1.md`): qué cambió y la salida real de cada comprobación.
2. Las dos rondas de revisión: qué bloqueó, cómo se cerró y qué notas quedan.
3. Las líneas que la revisión señala: `src/bodega.ts:63` y la prueba nueva.

Y decides lo que ninguna máquina decide aquí. Nosotros decidimos dos cosas, cada una en una línea de las reglas:

- `src/bodega.ts` calcula ahora la deuda y decide los bloqueos: pasa a riesgo alto.
- Una prueba que falta en dinero o bloqueos es **bloquea**, no nota. Así el revisor no la deja pasar como en la segunda corrida.

Las reglas están protegidas: las cambias tú, en `main`, y las llevas a la rama.

```console
$ git switch -q main
$ sed -i 's|^1. \*\*Dinero y bloqueos.\*\* Una multa, una deuda o un bloqueo que cambie sin una prueba que falle sin el cambio.$|& Si falta esa prueba, es **bloquea**, no nota.|' REVIEW.md
$ sed -i 's#    src/multas.ts|src/db.ts|#    src/multas.ts|src/bodega.ts|src/db.ts|#' scripts/riesgo.sh
$ git diff --stat
 REVIEW.md         | 2 +-
 scripts/riesgo.sh | 2 +-
 2 files changed, 2 insertions(+), 2 deletions(-)
$ git -c user.name=lab -c user.email=lab@ejemplo.lab commit -qam "Revisión: dinero sin prueba bloquea; src/bodega.ts es riesgo alto"
$ git switch -q hito-1-cuenta
$ git -c user.name=lab -c user.email=lab@ejemplo.lab merge -q --no-edit main
$ bash scripts/riesgo.sh main hito-1-cuenta
riesgo: alto (por src/bodega.ts) · personas que revisan: 2
```

Ahora el hito 1 pide dos personas. Esa es la mejora del 08 en pequeño: cada regla nueva sale de algo que pasó, no de lo que imaginas que pasará.

## Verifica

```console
$ cd ../..
$ bash exercises/05-revisor/check.sh
```

## Limpieza

Nada: el 06 sigue sobre `lab/bodega`.

## Lo que te llevas

- Un revisor con contexto nuevo y sin permiso de editar ve lo que el autor no ve. Aquí probó las pruebas rompiendo el código a propósito.
- `REVIEW.md` corto, con un orden de lo que importa y un formato que lee un script: `bloquea` o `nota`, como mucho 5.
- Tope de 3 rondas. Aquí bastaron 2 (1.35 USD); si no bastan, decide una persona.
- El revisor encuentra lo mismo de una corrida a otra, pero no siempre le da el mismo peso: la gravedad se fija en `REVIEW.md`.
- El riesgo por rutas es tosco a propósito: decide cuántas personas miran, no si el cambio está bien. El revisor encontró un hueco de dinero en un archivo de riesgo medio.
- Un comentario que repite el código y un `.md` que nadie pidió son pasivo: envejecen y el siguiente agente les cree. El check los rechaza, por archivo.
