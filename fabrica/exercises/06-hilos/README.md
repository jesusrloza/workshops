# 06 · Varias a la vez

> **Objetivo:** que una sesión principal reparta los tickets en hasta 3 hilos que no tocan los mismos archivos, y que un script los lance a la vez, cada uno en su worktree, su rama y su sesión. Antes hay que arreglar el freno del 04, que dentro de un worktree no cuenta las vueltas. Al final, las tres ramas se unen a `main` sin conflictos y `main` sigue en verde.

Hasta aquí la línea hacía una tarea cada vez. Para hacer varias a la vez no hace falta partir una tarea en roles: basta con repartir tareas **independientes**, cada una entera, en su propia sesión.

Independientes quiere decir, ante todo, que **no tocan los mismos archivos**. Si dos hilos cambian `src/servidor.ts`, al unirlos chocan, y resolver el choque lo hace una persona o un tercer agente que no escribió ninguno de los dos. Por eso el reparto es lo primero, y lo hace una sesión que no escribe código.

![Varias a la vez: la sesión principal reparte, tú firmas el plan, hilos.sh lanza tres hilos que no comparten archivos y al final se unen a main](../../docs/assets/diagrams/hilos.svg)

El límite es 3. Con más hilos, lo que se acumula no es código sino PRs esperando a una persona: es el límite de piezas en proceso de una fábrica.

## Antes de empezar

```console
$ bash exercises/06-hilos/check.sh --pre
```

Partes de `lab/bodega` como quedó en el 05: la rama `hito-1-cuenta`, revisada en 2 rondas.

## Pasos

### Paso 1 — El hito 1, a `main`

Los hilos salen de `main`, así que antes tiene que estar ahí lo que ya se dio por bueno. El 05 dijo riesgo alto, 2 personas. En el laboratorio, esas personas eres tú:

```console
$ cd lab/bodega
$ git switch -q main
$ git merge --no-ff -q hito-1-cuenta -m "Hito 1: cuenta del socio (revisado en 2 rondas; riesgo alto, 2 personas)"
$ bash scripts/check.sh | tail -n 1
check: todo en verde
```

### Paso 2 — El freno, dentro de un worktree

Cada hilo va a trabajar en un **worktree**: otra carpeta con su propia rama, que comparte el repositorio con `lab/bodega`. Así tres sesiones escriben a la vez sin pisarse los archivos.

```anatomia
git worktree add -q ../hilos/prueba -b prueba
git worktree add → crea otra carpeta de trabajo del mismo repositorio
../hilos/prueba → dónde: fuera de lab/bodega, una carpeta por hilo
-b prueba → con una rama nueva, que sale de la rama en la que estás
```

Antes de soltar a nadie, comprueba que el freno del 04 funciona ahí. Un `NOTAS.md` suelto basta para que `check.sh` falle, y llamas al freno 4 veces como lo haría el hook:

```console
$ git worktree add -q ../hilos/prueba -b prueba
$ cd ../hilos/prueba
$ cat .git
gitdir: …/fabrica/lab/bodega/.git/worktrees/prueba
$ touch NOTAS.md
$ for i in 1 2 3 4; do echo '{"session_id":"prueba"}' | bash scripts/freno.sh 2>&1 | head -n 2; done
scripts/freno.sh: line 10: .git/freno-prueba: Not a directory
freno (vuelta 1 de 3): scripts/check.sh no está en verde. No termines todavía:
scripts/freno.sh: line 10: .git/freno-prueba: Not a directory
freno (vuelta 1 de 3): scripts/check.sh no está en verde. No termines todavía:
scripts/freno.sh: line 10: .git/freno-prueba: Not a directory
freno (vuelta 1 de 3): scripts/check.sh no está en verde. No termines todavía:
scripts/freno.sh: line 10: .git/freno-prueba: Not a directory
freno (vuelta 1 de 3): scripts/check.sh no está en verde. No termines todavía:
```

**Siempre la vuelta 1.** En un worktree, `.git` no es una carpeta sino un archivo que apunta al repositorio, así que el freno no puede guardar su contador. Nunca llega a la tercera vuelta, y un hilo que no consigue el verde no pararía nunca: seguiría gastando hasta que alguien lo matara.

Con un solo hilo, en la carpeta principal, este fallo no se veía. Cambiar la forma de trabajar cambia lo que hay que comprobar. El arreglo es una línea: preguntarle a git dónde está su carpeta.

```console
$ cd ../../bodega
$ git worktree remove --force ../hilos/prueba && git branch -D -q prueba
$ cp ../../exercises/06-hilos/solution/scripts/{freno,hilos}.sh scripts/
$ git diff scripts/freno.sh
@@ -3,7 +3,8 @@
 # vuelve a trabajar con el motivo (exit 2). Como máximo 3 vueltas por sesión; a la cuarta, para y avisa.
 cd "$(dirname "$0")/.."
 sesion=$(jq -r .session_id)
-cuenta=".git/freno-$sesion"
+# En un worktree, .git es un archivo: el contador va en la carpeta git de cada worktree.
+cuenta="$(git rev-parse --git-dir)/freno-$sesion"
 salida=$(bash scripts/check.sh 2>&1)
 if [ $? -eq 0 ]; then rm -f "$cuenta"; exit 0; fi
 n=$(( $(cat "$cuenta" 2>/dev/null || echo 0) + 1 ))
$ git add scripts && git commit -qm "Freno y hilos: el contador vive en la carpeta git de cada worktree; hilos.sh lanza hasta 3 a la vez"
```

Lo haces tú porque `scripts/` está en las reglas deny: ningún agente puede cambiar su propio freno. Repite la prueba en un worktree nuevo:

```console
$ git worktree add -q ../hilos/prueba -b prueba && cd ../hilos/prueba && touch NOTAS.md
$ for i in 1 2 3 4; do echo '{"session_id":"prueba"}' | bash scripts/freno.sh 2>&1 | head -n 1; done
freno (vuelta 1 de 3): scripts/check.sh no está en verde. No termines todavía:
freno (vuelta 2 de 3): scripts/check.sh no está en verde. No termines todavía:
freno (vuelta 3 de 3): scripts/check.sh no está en verde. No termines todavía:
freno: 3 vueltas sin verde; la línea se detiene y lo revisa una persona
$ cd ../../bodega && git worktree remove --force ../hilos/prueba && git branch -D -q prueba
```

### Paso 3 — La sesión principal reparte

El reparto lo hace una sesión que **no escribe código**: solo lee los tickets y el código, y devuelve un plan. El prompt está en [`hilos.txt`](hilos.txt). Pide hasta 3 tickets sin archivos en común, con la lista completa de archivos de cada uno, y deja fuera lo que mueve dinero.

El plan tiene que leerlo un script, así que se pide con forma fija: un esquema JSON ([`hilos.schema.json`](hilos.schema.json)) con `hilos` (ticket, rama, archivos y por qué) y `descartados` (ticket y motivo).

```anatomia
claude -p "$(cat ../../exercises/06-hilos/hilos.txt)" --allowedTools "Read Glob Grep" --disallowedTools "Edit Write NotebookEdit Bash" --json-schema "$(cat ../../exercises/06-hilos/hilos.schema.json)" --output-format json > ../hilos-plan.json
--allowedTools "Read Glob Grep" → solo puede leer y buscar
--disallowedTools "Edit Write NotebookEdit Bash" → y no puede escribir ni ejecutar nada: repartir no es hacer
--json-schema → la respuesta final tiene que cumplir el esquema; llega en el campo structured_output
--output-format json → el resultado, el costo y los turnos, en un JSON que lee jq
```

```console
$ claude -p "$(cat ../../exercises/06-hilos/hilos.txt)" --allowedTools "Read Glob Grep" --disallowedTools "Edit Write NotebookEdit Bash" --json-schema "$(cat ../../exercises/06-hilos/hilos.schema.json)" --output-format json > ../hilos-plan.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD · \(.num_turns) turnos · \(.duration_ms/1000|round) s"' ../hilos-plan.json
0.53 USD · 12 turnos · 28 s
$ jq -r '.structured_output.hilos[] | "#\(.ticket) \(.rama): \(.archivos | join(", "))"' ../hilos-plan.json
#1 hilo-1-buscar: public/index.html, tests/buscar.test.ts
#2 hilo-2-devolver: public/cuenta.html, tests/devolver-pagina.test.ts
#10 hilo-10-inventario-csv: src/servidor.ts, tests/inventario-csv.test.ts
```

Tres tickets, tres zonas: la portada, la página de la cuenta y el servidor. En otra corrida, la sesión eligió los mismos tres y llamó `hilo-10-csv` a la rama del CSV: el reparto se repite, los nombres no siempre. Por eso los pasos siguientes leen las ramas de `docs/hilos.json` y no las escriben a mano. Lo más útil está en los **descartados**, cada uno con el archivo que chocaba:

```console
$ jq -r '.structured_output.descartados[] | "#\(.ticket): \(.motivo)"' ../hilos-plan.json | head -n 4
#3: Ya está hecho.
#4: El hito 1 (la cuenta) ya está hecho; lo que falta es el historial completo (hito 2 del plan). Choca en public/cuenta.html con #2 y en src/servidor.ts con #10; también cambia src/bodega.ts.
#5: Choca en src/servidor.ts con #10 (ruta para reservar) y, si se reserva desde la portada, en public/index.html con #1. También necesita src/db.ts y src/bodega.ts, de riesgo alto.
#6: Mueve dinero y desbloquea socios: va solo. Además el plan pide cerrar antes #11 y recomienda cerrar #12. Choca en src/servidor.ts con #10 y en public/cuenta.html con #2.
```

Y para el #10, la sesión ya pensó en el choque: el enlace de descarga iría en la portada, pero la portada es del #1, así que el enlace «queda para después».

### Paso 4 — Firmar el plan y lanzarlo

El plan es tuyo cuando lo firmas: va a `main` en un commit. Antes, `hilos.sh --dry-run` comprueba las tres reglas que no dependen de nadie (entre 1 y 3 hilos, ningún archivo en dos hilos, `src/multas.ts` va solo) y enseña qué va a lanzar:

```console
$ jq .structured_output ../hilos-plan.json > docs/hilos.json
$ bash scripts/hilos.sh docs/hilos.json --dry-run
hilo-1-buscar: public/index.html, tests/buscar.test.ts
hilo-2-devolver: public/cuenta.html, tests/devolver-pagina.test.ts
hilo-10-inventario-csv: src/servidor.ts, tests/inventario-csv.test.ts
$ git add docs/hilos.json && git commit -qm "Plan de hilos: #1, #2 y #10 a la vez"
```

Lee el script entero (`scripts/hilos.sh`, 33 líneas). Por cada hilo:

1. crea su worktree en `../hilos/<rama>` con una rama nueva desde `main`;
2. le da a una sesión nueva el ticket y su **carril**: «Toca solo estos archivos. Si necesitas otro, no lo toques: para y explícalo en el PR»;
3. la lanza con `claude -p --permission-mode auto` en segundo plano, con el freno del paso 2.

Cuando terminan las tres, da un parte: costo, el check de cada worktree, y si alguno **se salió de su carril** (archivos cambiados que no estaban en su lista).

```console
$ time bash scripts/hilos.sh docs/hilos.json
hilo-1-buscar · 0.62 USD, 15 turnos · check: todo en verde · fuera del carril: nada
hilo-2-devolver · 0.98 USD, 20 turnos · check: todo en verde · fuera del carril: nada
hilo-10-inventario-csv · 0.47 USD, 8 turnos · check: todo en verde · fuera del carril: nada

real	5m52.650s
```

Tres tickets, 2.07 USD, tres ramas en verde y ninguna fuera de su carril.

### Paso 5 — Lo que da el paralelo, y lo que no

Mira cuánto tardó cada hilo por separado:

```console
$ for r in ../hilos/hilo-*.json; do jq -r '"\(input_filename): \(.duration_ms/1000|round) s"' $r; done
../hilos/hilo-10-inventario-csv.json: 42 s
../hilos/hilo-1-buscar.json: 70 s
../hilos/hilo-2-devolver.json: 350 s
```

Uno tras otro habrían sido 462 s. En paralelo fueron 352, porque **el más lento marca el ritmo**. El costo es el mismo: el paralelo no ahorra dinero, ahorra tu espera, y solo tanto como lo que tardan los demás mientras el más lento termina.

Lee lo que dejó el #2 en su PR (`git show hilo-2-devolver:docs/pr/hilo-2-devolver.md`) y en su respuesta (`jq -r .result ../hilos/hilo-2-devolver.json`). Fue el que más tardó porque probó más:

> **No pide confirmación:** pulsar por error en una herramienta vencida crea la multa, puede bloquear al socio y no se deshace desde la página. El ticket no pedía confirmar; yo lo añadiría para las vencidas.

Eso es una decisión de producto, y llega como pregunta, no como cambio. El hilo se quedó en su carril.

Y comprueba, con git y no con el parte, que ninguna rama cambió un archivo de otra:

```console
$ plan=$(git log -1 --format=%h -- docs/hilos.json)
$ for r in $(jq -r ".hilos[].rama" docs/hilos.json); do echo "$r: $(git diff --shortstat $plan $r)"; done
hilo-1-buscar:  3 files changed, 108 insertions(+)
hilo-2-devolver:  3 files changed, 183 insertions(+), 3 deletions(-)
hilo-10-inventario-csv:  3 files changed, 106 insertions(+)
```

`$plan` es el commit del plan, del que salieron las tres ramas. Tres archivos por rama: los dos de su carril y su PR.

### Paso 6 — Unir

Cada rama pasa por `riesgo.sh` del 05, que dice cuántas personas la miran:

```console
$ for r in $(jq -r ".hilos[].rama" docs/hilos.json); do bash scripts/riesgo.sh main $r | head -n 1; done
riesgo: medio (por public/index.html) · personas que revisan: 1
riesgo: medio (por public/cuenta.html) · personas que revisan: 1
riesgo: medio (por src/servidor.ts) · personas que revisan: 1
```

Una persona cada una: tú. Mira los diffs y únelas. Como no comparten archivos, git no encuentra nada que resolver:

```console
$ for r in $(jq -r ".hilos[].rama" docs/hilos.json); do git merge --no-ff -q $r -m "Une $r" || break; done
$ bash scripts/check.sh
ok   pruebas (bun test)
ok   el servidor arranca y responde en /salud
ok   la página carga
ok   se puede prestar una herramienta
ok   sin .md sueltos ni comentarios de más
check: todo en verde
```

El check de `main` va **después** de unir, no se da por supuesto. Dos ramas en verde que no comparten archivos pueden romperse juntas: una cambia lo que devuelve una función y la otra la usa. Que no compartan archivos evita los conflictos de git, no los de comportamiento.

Por último, quita los worktrees. Las ramas se quedan:

```console
$ for r in $(jq -r ".hilos[].rama" docs/hilos.json); do git worktree remove ../hilos/$r; done
$ git worktree list --porcelain | grep -c ^worktree
1
```

## Verifica

```console
$ cd ../..
$ bash exercises/06-hilos/check.sh
```

Comprueba, en clones:

- que el freno para a la cuarta vuelta dentro de un worktree;
- que `hilos.sh` rechaza un plan con un archivo en dos hilos y uno de 4 hilos;
- que el plan está en `main`, con una rama y un PR por hilo;
- que ninguna rama cambia un archivo de otra y que cada una está en verde por separado;
- que las tres están unidas y `main` sigue en verde.

## Retos

1. ⭐ **Un plan que choca.** Escribe a mano un `docs/hilos.json` con el #8 (modo oscuro) y el #1, los dos en `public/index.html`. ¿Qué dice `hilos.sh --dry-run`?
2. ⭐⭐ **El carril, antes y no después.** El parte detecta un hilo fuera de su carril cuando ya terminó. Escribe un hook `PreToolUse` que niegue un `Edit` o un `Write` fuera de la lista de archivos del hilo. ¿Dónde lee el hook esa lista?
3. ⭐⭐⭐ **La siguiente tanda.** Pide otro plan ahora que `main` tiene las tres ramas. ¿Sigue proponiendo el #8? ¿Qué hace con el #11 y el #12, que el primer plan dejó para «justo después»?

<details>
<summary>Pista</summary>

- **1.** `hilos: estos archivos están en más de un hilo: public/index.html`, y sale con 1 sin lanzar nada.
- **2.** `hilos.sh` puede dejar la lista en un archivo del worktree (por ejemplo `$(git rev-parse --git-dir)/carril`); el hook lee `tool_input.file_path` de su entrada y sale con 2 si no está en la lista.
- **3.** Lo que mueve dinero va solo: lo esperable es un plan de un hilo.

</details>

## Limpieza

Nada: el 07 sigue sobre `lab/bodega`, con estas tres ramas ya unidas.

## Lo que te llevas

- Paralelizar es repartir tareas **independientes**, cada una entera en su sesión; no partir una tarea en roles.
- Independientes quiere decir sin archivos en común. Lo decide una sesión que no escribe código, y un script comprueba el plan antes de lanzar nada.
- Hasta 3 a la vez: lo que se acumula son PRs esperando a una persona.
- Cambiar cómo trabaja la línea cambia lo que hay que comprobar: el freno del 04 no contaba dentro de un worktree.
- El paralelo ahorra espera, no dinero, y el más lento marca el ritmo: aquí 352 s en vez de 462, por el mismo 2.07 USD.
- Sin archivos en común no hay conflictos de git, pero `main` se comprueba igual después de unir.
