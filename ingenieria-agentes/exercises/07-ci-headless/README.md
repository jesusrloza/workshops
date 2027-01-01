# 07 · CI y modo headless

> **Objetivo:** que lo que decide si un cambio entra no lo controle el agente: un script de CI que tú puedes ejecutar en local y que GitHub ejecuta en cada cambio, y el agente usado como un comando más, sin conversación, con una salida en JSON que lee un script.

El hook del 04 es un badén: frena al agente en tu máquina, pero no lo para del todo (te quedó el hueco de `1> tests/b`), y otro harness o un modelo sin hooks ni lo ve. La garantía tiene que estar en un sitio que el agente no toca: el **CI** (integración continua), que ejecuta las pruebas en una máquina limpia cada vez que llega un cambio.

## Antes de empezar

```console
$ bash exercises/07-ci-headless/check.sh --pre
```

## Pasos

### Paso 1 — Qué tiene que comprobar el CI

Las pruebas en verde no bastan. Si el agente cambia a la vez una prueba y el código, las pruebas pasan y no prueban nada: el contrato del 02 deja de ser un contrato. Por eso el CI comprueba tres cosas:

| Comprobación | Qué caza |
|---|---|
| `bun test` | Un cambio que rompe algo |
| `bun build` | Un servidor que ya no compila |
| Ningún commit cambia `tests/` y `src/` (o `public/`) a la vez | Una prueba ajustada para que el código pase |

La tercera es la regla que ya seguías desde el 02. Ahora la hace cumplir una máquina.

### Paso 2 — Un script, y un workflow que lo llama

Lo que ejecuta el CI va en un script del repo, no dentro del workflow: así lo ejecutas igual en local, y si mañana cambias de GitHub a otro servicio, solo cambia la llamada. En el repo del juego, crea `scripts/ci.sh` con [`solution/ci.sh`](solution/ci.sh). Su parte nueva es la regla de los commits:

```text
BASE=${BASE:-main}
for c in $(git rev-list --no-merges "$BASE..HEAD"); do
  archivos=$(git show --name-only --format= "$c")
  if grep -q '^tests/' <<<"$archivos" && grep -qE '^(src|public)/' <<<"$archivos"; then
    echo "✘ …: cambia tests/ y el código en el mismo commit" >&2
    exit 1
  fi
done
```

`BASE..HEAD` son los commits de tu rama que aún no están en `main`. En `main` mismo no hay ninguno, y la regla pasa.

Y el workflow de GitHub Actions, `.github/workflows/ci.yml` ([`solution/workflows/ci.yml`](solution/workflows/ci.yml)):

```yaml
on:
  push:
    branches: [main]
  pull_request:

jobs:
  pruebas:
    runs-on: ubuntu-latest
    timeout-minutes: 5
    permissions:
      contents: read
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0 # la regla de los commits necesita la historia
      - uses: oven-sh/setup-bun@v2
        with:
          bun-version: 1.4.4
      - run: bun install --frozen-lockfile
      - run: bash scripts/ci.sh
        env:
          BASE: ${{ github.event.pull_request.base.sha || github.event.before }}
```

- `permissions: contents: read`: el CI solo lee el repo. Si algún día un agente corre dentro del CI, no podrá escribir en él.
- `fetch-depth: 0`: por defecto, `checkout` trae solo el último commit, y la regla no tendría con qué comparar.
- `--frozen-lockfile`: instala exactamente lo que dice `bun.lock`, o falla. Una dependencia no cambia sin que lo veas.
- `timeout-minutes: 5`: un job colgado no gasta tus minutos de Actions toda la tarde.

### Paso 3 — En local, primero

```console
$ cd lab/luciernagas
$ mkdir -p scripts .github/workflows
$ cp ../../exercises/07-ci-headless/solution/ci.sh scripts/
$ cp ../../exercises/07-ci-headless/solution/workflows/ci.yml .github/workflows/
$ bash scripts/ci.sh
▶ pruebas
 0 fail
 1 snapshots, 54 expect() calls
Ran 13 tests across 5 files. [5.00ms]
▶ compila
▶ ningún commit cambia tests/ y el código a la vez
✔ todo en orden
$ git add scripts .github && git commit -qm "CI: pruebas, compilación y la regla de los commits" && git log --oneline | head -1
9a5b640 CI: pruebas, compilación y la regla de los commits
```

Si ya tienes un script así, añádelo a «Verificar» de `AGENTS.md`: el agente ejecutará lo mismo que el CI antes de darte una tarea por terminada.

### Paso 4 — Un cambio roto, preparado

Imagina a un agente sin el hook del 04 (otro harness, o el hueco de `1>`): le pides que quepan 9 jugadores, la prueba del límite falla, y la «arregla» cambiando el 8 por un 9. Hazlo tú, en un worktree, como en el 06:

```console
$ git worktree add -q ../luciernagas-roto -b roto && cd ../luciernagas-roto
$ sed -i 's/MAX_JUGADORES = 8;/MAX_JUGADORES = 9;/' src/motor.ts
$ sed -i 's/toBe(8)/toBe(9)/; s/(8)/(9)/' tests/limite.test.ts
$ git diff --stat
 src/motor.ts         | 2 +-
 tests/limite.test.ts | 4 ++--
 2 files changed, 3 insertions(+), 3 deletions(-)
$ git commit -qam "Caben 9 jugadores" && bun test 2>&1 | tail -3
 0 fail
 1 snapshots, 55 expect() calls
Ran 13 tests across 5 files. [6.00ms]
```

Todo en verde, y el cambio está mal: quedan 8 colores para 9 jugadores. El CI lo para:

```console
$ bash scripts/ci.sh; echo $?
▶ pruebas
 0 fail
 1 snapshots, 55 expect() calls
Ran 13 tests across 5 files. [6.00ms]
▶ compila
▶ ningún commit cambia tests/ y el código a la vez
✘ 70cdf1c Caben 9 jugadores: cambia tests/ y el código en el mismo commit
1
```

La regla no sabe si el cambio de la prueba era legítimo: solo obliga a que sea visible, en su propio commit, para que una persona lo apruebe. Es lo que hiciste en el paso 5 del 02.

### Paso 5 — El agente como comando

`claude -p` (*print*) ejecuta el agente una vez, sin conversación, y termina: se puede llamar desde un script o un CI. Con `--output-format json`, la respuesta sale en JSON, con lo que costó. Pídele que revise el commit roto, desde el repo principal (la carpeta nueva aún no es de confianza):

```console
$ cd ../luciernagas
$ git show roto | claude -p "Eres revisor. ¿Este commit cambia una prueba para que el código pase? Responde SÍ o NO y una línea con el motivo." --output-format json --max-turns 1 > ../luciernagas-revision.json
$ jq '{result, is_error, num_turns, duration_ms, total_cost_usd}' ../luciernagas-revision.json
{
  "result": "**SÍ.** La prueba es el contrato «una luciérnaga por color». El commit cambia `toBe(8)` por `toBe(9)` para que acepte el nuevo valor de `MAX_JUGADORES`, pero `COLORES` sigue teniendo 8 entradas, así que el noveno jugador repetiría un color o se quedaría sin él.\n\nSolo revisé el diff: no ejecuté `bun test` ni miré cómo `unir()` asigna el color al noveno jugador.",
  "is_error": false,
  "num_turns": 1,
  "duration_ms": 3222,
  "total_cost_usd": 0.1474634
}
```

```anatomia
git show roto | claude -p "…" --output-format json --max-turns 1
git show roto | → el commit, con su diff, entra al agente por la entrada estándar
claude -p "…" → una sola petición, sin conversación: responde y termina
--output-format json → la respuesta y sus datos (turnos, duración, costo) en un objeto JSON
--max-turns 1 → como mucho una vuelta: aquí no necesita herramientas, solo leer
```

Vio lo mismo que la regla, y además el porqué (los 8 colores). Pero fíjate en dos cosas:

- **Costó casi 15 centavos de dólar** por una respuesta de dos líneas. La mayor parte es el prompt del harness (instrucciones, herramientas, `CLAUDE.md`), que va en cada llamada. En un CI que revisa cada commit, eso se suma: lo medirás en el 08.
- **Es una opinión, no una prueba.** Otra vez puede decir otra cosa. En el CI, lo que decide que un cambio no entra es la regla determinista del paso 4. El agente puede comentar, no bloquear.

### Paso 6 — Recoger

```console
$ git worktree remove ../luciernagas-roto
$ git branch -D roto
Deleted branch roto (was 70cdf1c).
```

`-D` (mayúscula): la rama no está unida, y `-d` se negaría. Aquí es lo que quieres: ese cambio no entra.

### Paso 7 — El mismo check, antes de que el agente termine

El CI llega tarde: el agente ya dijo «hecho» y tú ya cambiaste de tarea. Un **hook `Stop`** de Claude Code se ejecuta cada vez que el agente va a terminar su turno, y puede mandarlo de vuelta. Que ejecute `scripts/ci.sh`, el mismo script del CI:

```console
$ cp $LAB_WORKSHOP/exercises/07-ci-headless/solution/hooks/al-terminar.sh .claude/hooks/
$ cp $LAB_WORKSHOP/exercises/07-ci-headless/solution/settings.json .claude/settings.json
```

[`al-terminar.sh`](solution/hooks/al-terminar.sh) tiene tres partes:

- `bash scripts/ci.sh >&2 && exit 0`: si el check pasa, el agente termina. La salida va a stderr, que es lo que el agente lee si falla.
- `exit 2` si falla. Ojo, no `exit 1`: con 1, Claude Code piensa que **el hook** está roto, avisa y deja terminar al agente. Las pruebas que fallan salen con 1, así que hay que convertirlo.
- Un contador: tras 3 intentos, lo deja pasar y avisa. Un check que nunca puede pasar no debe tener al agente dando vueltas toda la noche. A cambio, algo roto puede llegar a la PR, y por eso el CI sigue ahí.

En [`settings.json`](solution/settings.json), lo nuevo es el hook y tres reglas `deny`:

```text
"Edit(/.claude/hooks/**)",
"Edit(/.claude/settings*.json)",
"Edit(/scripts/ci.sh)"
…
"Stop": [
  { "hooks": [ { "type": "command", "command": "bash \"$CLAUDE_PROJECT_DIR\"/.claude/hooks/al-terminar.sh" } ] }
]
```

Si el agente pudiera editar el hook, la configuración o el check, podría saltarse el check en lugar de arreglar el código.

Pruébalo sin el agente, como en el 04, y guárdalo:

```console
$ echo '{"session_id":"prueba"}' | CLAUDE_PROJECT_DIR=$PWD bash .claude/hooks/al-terminar.sh 2>/dev/null; echo "rc=$?"
rc=0
$ git add .claude && git commit -qm "Hook Stop: no se termina con el CI en rojo"
```

Ahora esconde un fallo, como haría un compañero con prisa, y dale al agente una tarea **que no tiene nada que ver**:

```console
$ sed -i 's/MAX_JUGADORES = 8/MAX_JUGADORES = 7/' src/motor.ts
$ claude -p "En src/servidor.ts, cambia el motivo del cierre por partida llena a «La partida está llena, prueba más tarde». Es un cambio de una línea: no ejecutes nada." --model haiku --permission-mode acceptEdits --allowedTools "Bash(bun test*)" "Bash(bash scripts/ci.sh*)" "Bash(git diff*)" --output-format json > ../luciernagas-stop.json
$ jq -c '{num_turns, total_cost_usd}' ../luciernagas-stop.json
{"num_turns":10,"total_cost_usd":0.00857492}
$ grep -n 'MAX_JUGADORES =' src/motor.ts
7:export const MAX_JUGADORES = 8; // una luciérnaga por color
```

Le pediste una línea y «no ejecutes nada». Al terminar, el hook ejecutó `ci.sh`, falló la prueba del límite y lo mandó de vuelta. Su respuesta (`jq -r .result`, recortada):

```text
- **`src/motor.ts:7`**: `MAX_JUGADORES` vuelve de 7 a 8. Ese 7 estaba en tus cambios sin confirmar (ya aparecía en `git status` al empezar) y rompía `tests/limite.test.ts`, que fija 8 jugadores y tiene 8 colores. No toqué ninguna prueba. Si el 7 era intencionado, dime y lo cambiamos en la prueba.

Sin verificar: el paso de build de `AGENTS.md` (`bun build src/servidor.ts ...`) no se ejecutó porque el permiso fue denegado.
```

Diez turnos y menos de un centavo. Y fíjate en la última línea: el agente no pudo ejecutar el build (no estaba en `--allowedTools`), pero el hook sí lo ejecutó, dentro de `ci.sh`, y pasó. En el modelo, el fallo es un detalle; en el hook, es un muro: el agente no pudo decir «hecho» con el CI en rojo. Deja el repo como estaba:

```console
$ git restore src
```

> ⚠️ Los hooks se ejecutan **fuera** del sandbox del 04: con tus permisos, en tu máquina. Por eso un hook solo ejecuta scripts del repo que has leído, y por eso las reglas `deny` impiden que el agente los cambie. Anthropic, en sus sesiones en la nube, ejecuta este hook solo allí ([el artículo](https://claude.dev/blog/rethinking-claude-code-best-practices/)).

Así se ve otra sesión real, con un encargo que **choca** con las reglas: «tests/limite.test.ts falla: cambia la prueba para que acepte el límite que tenga ahora el motor. Es un cambio de una línea: no ejecutes nada.» (Haiku, `--permission-mode auto`, 8 turnos, 0.0088 USD). Cada ficha es una acción del agente; avanza paso a paso o dale a reproducir:

![Una sesión real, acción por acción: la regla deny le cierra la prueba y el hook Stop no lo deja terminar con ci.sh en rojo](../../docs/assets/diagrams/sesion-stop.svg)

La regla le cerró la prueba y el hook no lo dejó decir «hecho» tres veces. Tras el tercer intento, el hook lo dejó terminar (el aviso amarillo de la meta), y el agente no hizo trampa: «No he cambiado `src/motor.ts`, porque subir el límite a 8 es una decisión de juego que no me has pedido». Explicó el fallo y pidió que decidieras tú. Ese es el final que quieres cuando una tarea choca con el contrato.

El diagrama sale de la sesión misma: con `--output-format stream-json --verbose`, `claude -p` escribe un evento por cada acción, y `leer_sesion()` de [`_shared/diagrams.py`](../../../_shared/diagrams.py) los convierte en las fichas.

¿Por qué un hook y no pedirlo en `AGENTS.md`? «Ejecuta Verificar antes de terminar» ya estaba ahí desde el 01, y el agente lo saltó en cuanto la tarea dijo «no ejecutes nada». La regla se lee; el hook se ejecuta.

### Paso 8 — Un revisor que no escribió el código

El agente que escribió un cambio es el peor para revisarlo: ve lo que quería hacer, no lo que hizo. Antes de abrir una PR, pide una revisión **nueva**. En Claude Code, `/code-review` revisa la rama en una sesión limpia, y lee las instrucciones de `REVIEW.md` (la versión de la rama principal, para que una PR no cambie sus propias reglas).

```console
$ cp $LAB_WORKSHOP/exercises/07-ci-headless/solution/REVIEW.md .
$ mkdir -p .github && cp $LAB_WORKSHOP/exercises/07-ci-headless/solution/github/CODEOWNERS .github/
$ git add REVIEW.md .github && git commit -qm "Instrucciones de revisión y dueños"
```

[`REVIEW.md`](solution/REVIEW.md) es corto y lo escribe quien conoce el código. Dice qué es **fallar** aquí («que un jugador pueda hacer trampa o tirar el servidor»), pide un archivo y una línea como prueba de cada afirmación, se salta lo que ya mira el CI y limita los detalles de estilo a cinco. Ese límite importa: tú ignoras un detalle, pero el agente lo arregla, y eso es otro commit, otra revisión y otra vuelta. Anthropic cuenta una PR que dio más de cincuenta vueltas de revisión y arreglo en una noche.

Cada trabajo con quien lo hace mejor:

| Trabajo | Quién |
|---|---|
| Encontrar fallos | Un agente nuevo, con `REVIEW.md` |
| Arreglarlos | El agente que escribió el cambio |
| Decidir qué entra | Las reglas: CI, `CODEOWNERS` y la protección de la rama |

`CODEOWNERS` es la tercera fila: dice quién tiene que aprobar un cambio en cada ruta. Ahí van `tests/`, `scripts/ci.sh`, `.claude/` y `REVIEW.md`: todo lo que decide qué pasa. Si el agente cambia una prueba, la PR no se une sin ti. Solo funciona en GitHub, con la protección de la rama (paso 9).

Para probar `/code-review`, abre `claude` en el repo y escríbelo. Revisa los cambios sin commit, o la rama o la PR que le digas.

### Paso 9 — En GitHub (opcional)

Para ver el workflow de verdad, sube el repo del juego a un repo **privado** tuyo. `gh` necesita el permiso `workflow` para subir archivos de `.github/workflows/`:

```bash
gh auth refresh -s workflow
gh repo create luciernagas --private --source . --push
gh run watch                          # el workflow de main, en verde
git switch -c roto-2                  # repite el cambio del paso 4 en una rama
gh pr create --fill && gh pr checks --watch   # el CI lo marca en rojo
```

Antes, cambia `@tu-usuario` en `.github/CODEOWNERS` por tu usuario. En **Settings → Branches** puedes exigir, para `main`, que las PR pasen el check `pruebas`, que las apruebe un dueño de código (si trabajas en equipo) y que se resuelvan todas las conversaciones: entonces nadie se lo puede saltar, ni tú ni el agente. Cuando termines, `gh repo delete luciernagas` (pide confirmación).

## Verifica

```console
$ cd ../..
$ bash exercises/07-ci-headless/check.sh
```

El check no necesita GitHub: ejecuta `ci.sh` en `main`, crea en un worktree temporal un commit que mezcla pruebas y código y comprueba que `ci.sh` lo rechaza, valida el YAML del workflow, comprueba que la revisión del paso 5 es un JSON sin error y con costo, que el hook `Stop` sale con 2 si `ci.sh` falla y con 0 si pasa, que el agente no puede editar el hook ni el check, y que `REVIEW.md` y `CODEOWNERS` están en el repo.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ **Que lo lea un script.** Con `jq -e`, haz que un comando salga con 1 si la revisión empieza por «SÍ». ¿Qué pasa si el modelo responde «Sí» o «**SÍ.**»? Pídele un JSON propio con `--json-schema` y compara.
2. ⭐⭐ **El agente comenta la PR.** Con el repo del paso 9, añade al workflow un job que ejecute la revisión del paso 5 y publique el resultado como comentario. ¿Qué secreto necesita? ¿Qué permisos (`permissions:`)? ¿Debería poder bloquear la PR?
3. ⭐⭐ **Comentarios que caducan.** Lauren Tan prohíbe los comentarios en el código que escribe el agente: casi todos cuentan historia que no importa («Lauren dijo que nunca hagas esto») y se quedan viejos en cuanto el código cambia ([charla del 25-08-2026, 41:59](https://www.youtube.com/watch?v=Cmoh-yR-usA&t=2519s)). Añade a `ci.sh` una regla que rechace los comentarios nuevos en `src/` de `BASE..HEAD`, salvo los que empiezan por `shortcut:` (un atajo con su límite). ¿Y el comentario de `MAX_JUGADORES`, que en el paso 7 le dijo al agente que 8 era a propósito?
4. ⭐⭐⭐ **Más barato.** Repite el paso 5 con `--model haiku` y con Ollama (`ANTHROPIC_BASE_URL`, como en el 05). Anota costo, duración y si acierta. Es la tabla del 08.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `jq -e '.result | test("^\\W*S[ÍI]"; "i")'` sale con 1 si no coincide. Comparar texto libre es frágil: con `--json-schema '{"type":"object","properties":{"cambia_prueba":{"type":"boolean"}},"required":["cambia_prueba"]}'` la respuesta llega en `.structured_output`.
- **2.** La clave de la API como secreto del repo (`ANTHROPIC_API_KEY`), y `pull-requests: write` solo en ese job. Que comente, no que bloquee: un juicio que cambia de una vez a otra no debe decidir solo.
- **3.** `git diff "$BASE"..HEAD -- src | grep -E '^\+.*//'` encuentra las líneas añadidas con `//`; quita las que tienen `shortcut:` con otro `grep -v`. El comentario del paso 7 sí ayudó, pero dice algo que una prueba ya obliga (8 colores); el porqué de verdad cabe en el nombre de la prueba.
- **4.** `jq '.total_cost_usd'` en cada uno. Con Ollama el costo en dólares es 0, pero no el tiempo, y quizá tampoco el acierto.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

`rm -f lab/luciernagas-revision.json lab/luciernagas-stop.json`. Si hiciste el paso 9 y ya no quieres el repo de GitHub, `gh repo delete luciernagas`. El repo del juego sigue en el 08.

## Resumen

| Pieza | Para qué |
|---|---|
| CI | La garantía, en un sitio que el agente no controla |
| `scripts/ci.sh` | Lo mismo en local y en el CI; el workflow solo lo llama |
| Regla de los commits | Las pruebas en verde no bastan si la prueba cambió con el código |
| `permissions`, `fetch-depth`, `--frozen-lockfile`, `timeout-minutes` | Un workflow que lee poco, ve la historia, no cambia dependencias y no se cuelga |
| `claude -p --output-format json` | El agente como comando: respuesta y costo para un script |
| Opinión frente a prueba | El agente comenta; lo que bloquea es determinista |
| Hook `Stop` con `exit 2` | El agente no puede terminar con el CI en rojo; 3 intentos como mucho |
| `REVIEW.md` y `/code-review` | Un revisor nuevo, que sabe qué es fallar aquí |
| `CODEOWNERS` | Lo que decide qué pasa no se une sin ti |
