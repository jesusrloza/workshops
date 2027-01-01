# 06 · En paralelo

> **Objetivo:** dar dos tareas a la vez a dos agentes sin que se pisen: cada uno en su **git worktree**, con su rama y su contrato, y al final un merge sin conflictos con todas las pruebas en verde.

Un agente trabaja solo mientras tú haces otra cosa, y lo natural es lanzar otro. Si los dos comparten carpeta, uno ve los cambios a medias del otro: una prueba falla por algo que no es suyo, un `git add -A` se lleva lo ajeno y un commit acaba con trabajo de los dos. Le pasó al autor de este taller mientras lo escribía: dos sesiones en la misma carpeta, y un commit se llevó un ejercicio a medio hacer.

Un **worktree** es otra carpeta del mismo repo, con su propia rama. Comparte la historia (`.git`), pero los archivos de cada uno no se tocan.

## Antes de empezar

```console
$ bash exercises/06-en-paralelo/check.sh --pre
```

## Pasos

### Paso 1 — Dos tareas que no se cruzan

Las dos funciones nuevas del juego:

| Rama | Tarea | Toca |
|---|---|---|
| `limite` | Como mucho 8 luciérnagas, una por color; la novena recibe «La partida está llena» | `unir` en `src/motor.ts`, `open` en `src/servidor.ts` |
| `ronda` | Quien llega a 30 puntos gana la ronda; el cliente lo anuncia y todos vuelven a 0 | funciones nuevas al final de `src/motor.ts`, el bucle de `src/servidor.ts`, `public/index.html` |

Las dos tocan `motor.ts` y `servidor.ts`, pero en sitios distintos: git las une solo. Si dos tareas cambian **las mismas líneas**, el merge choca (lo verás en el reto 1). Elegir tareas que no se cruzan es trabajo tuyo, antes de lanzar a nadie: es la parte de «arquitectura» del trabajo en paralelo.

### Paso 2 — Dos worktrees

Desde el repo del juego:

```console
$ cd lab/luciernagas
$ git worktree add ../luciernagas-limite -b limite
Preparing worktree (new branch 'limite')
HEAD is now at 1b2305d Servidor MCP del repo y sugerencias
$ git worktree add ../luciernagas-ronda -b ronda
Preparing worktree (new branch 'ronda')
HEAD is now at 1b2305d Servidor MCP del repo y sugerencias
$ git worktree list
/home/ana/ingenieria-agentes/lab/luciernagas        1b2305d [main]
/home/ana/ingenieria-agentes/lab/luciernagas-limite 1b2305d [limite]
/home/ana/ingenieria-agentes/lab/luciernagas-ronda  1b2305d [ronda]
```

```anatomia
git worktree add ../luciernagas-limite -b limite
git worktree add → crea una carpeta nueva que comparte el repo (la historia, las ramas, las etiquetas)
../luciernagas-limite → dónde: fuera del repo, al lado, para que el juego no se vea a sí mismo dentro
-b limite → crea la rama limite (desde HEAD) y la deja activa en esa carpeta
```

Una rama solo puede estar activa en un worktree a la vez: si intentas `git switch limite` en `lab/luciernagas`, git se niega y te dice dónde está.

Lo que está en `.gitignore` no viaja: el worktree nuevo no tiene `node_modules/` (ni `.env`). Las pruebas del juego no lo necesitan, pero el servidor MCP del 05 sí:

```console
$ cd ../luciernagas-limite
$ bun install
bun install v1.4.4 (38afee6c8)

+ @modelcontextprotocol/sdk@1.32.3
+ zod@4.6.7

92 packages installed [12.00ms]
$ cd ../luciernagas-ronda && bun install >/dev/null && cd ../luciernagas
```

`.claude/` (la skill, el hook y los permisos) sí viaja, porque está en el repo: los dos agentes tendrán las mismas reglas.

### Paso 3 — Un contrato en cada rama

Igual que en el 02: las pruebas las escribes tú, en un commit propio, y el agente no las toca. Copia [`solution/limite.test.ts`](solution/limite.test.ts) a `tests/` del worktree `limite` y [`solution/ronda.test.ts`](solution/ronda.test.ts) a `tests/` de `ronda`. La del límite:

```ts
test("caben MAX_JUGADORES (8) y la siguiente no entra", () => {
  const p = crearPartida(semilla(1));
  expect(MAX_JUGADORES).toBe(8);
  for (let i = 0; i < MAX_JUGADORES; i++) expect(unir(p, `j${i}`, `J${i}`)).not.toBeNull();
  expect(unir(p, "otra", "Otra")).toBeNull();
  expect(p.jugadores.size).toBe(MAX_JUGADORES);
  expect(p.jugadores.has("otra")).toBe(false);
});
```

En rojo y al repo, en cada worktree:

```console
$ cd ../luciernagas-limite
$ bun test 2>&1 | grep -oE "Export named '\w+' not found|^ [0-9]+ (pass|fail)$"
Export named 'MAX_JUGADORES' not found
 9 pass
 1 fail
$ git add tests && git commit -qm "Contrato: límite de jugadores" && git log --oneline | head -1
acaa318 Contrato: límite de jugadores
$ cd ../luciernagas-ronda
$ bun test 2>&1 | grep -oE "Export named '\w+' not found|^ [0-9]+ (pass|fail)$"
Export named 'META' not found
 9 pass
 1 fail
$ git add tests && git commit -qm "Contrato: rondas" && git log --oneline | head -1
168c41d Contrato: rondas
```

El fallo dice qué falta (`MAX_JUGADORES`, `META`): el contrato ya nombra lo que el agente tiene que crear.

### Paso 4 — Dos agentes a la vez

Abre un agente en **cada** worktree. Es una carpeta nueva: la primera vez, `claude` pregunta si confías en ella.

**Con herdr.** `herdr` (Apache-2.0) es un gestor de terminales para agentes: varios paneles en una ventana, y en cada uno ves si el agente está trabajando, esperando que apruebes algo o ya terminó. Arráncalo con `herdr`, abre un panel en `lab/luciernagas-limite` y otro en `lab/luciernagas-ronda`, y en cada uno ejecuta `claude`. También sabe crear el worktree y abrirle un panel a la vez (`herdr worktree create --help`).

**Sin herdr.** Dos pestañas de la terminal, una por worktree. Funciona igual; lo que pierdes es ver de un vistazo cuál te necesita.

El encargo para `limite`:

```text
Implementa el límite de jugadores para que pase tests/limite.test.ts.
En el servidor, si la partida está llena, cierra el WebSocket con el código 1013
y el motivo «La partida está llena».
No modifiques nada en tests/. Al terminar, ejecuta lo de «Verificar» de AGENTS.md.
```

Y para `ronda`:

```text
Implementa las rondas para que pase tests/ronda.test.ts.
En el servidor, tras cada avance, si hay ganador envía {"ganador": nombre} a todos
y empieza una ronda nueva. En el cliente, muestra «¡nombre gana la ronda!» 3 segundos.
No modifiques nada en tests/. Al terminar, ejecuta lo de «Verificar» de AGENTS.md.
```

Mientras trabajan, tú no tocas ninguna de las dos carpetas. Lo que hagan cambia de una vez a otra; una implementación que cumple cada contrato está en [`solution/limite/`](solution/limite/) y [`solution/ronda/`](solution/ronda/).

### Paso 5 — Cada rama en verde, por separado

Antes de unir nada, cada rama tiene que pasar por sí sola. Si no, en el merge no sabrás de quién es el fallo:

```console
$ cd ../luciernagas-limite
$ bun test 2>&1 | tail -3
 0 fail
 1 snapshots, 50 expect() calls
Ran 10 tests across 4 files. [6.00ms]
$ git diff --stat
 src/motor.ts    | 5 ++++-
 src/servidor.ts | 5 ++++-
 2 files changed, 8 insertions(+), 2 deletions(-)
$ git add src && git commit -qm "Límite de jugadores: una luciérnaga por color" && git log --oneline | head -3
3b94671 Límite de jugadores: una luciérnaga por color
acaa318 Contrato: límite de jugadores
1b2305d Servidor MCP del repo y sugerencias
$ cd ../luciernagas-ronda
$ bun test 2>&1 | tail -3
 0 fail
 1 snapshots, 42 expect() calls
Ran 12 tests across 4 files. [5.00ms]
$ git diff --stat
 public/index.html |  6 ++++++
 src/motor.ts      | 14 ++++++++++++++
 src/servidor.ts   |  7 ++++++-
 3 files changed, 26 insertions(+), 1 deletion(-)
$ git add src public && git commit -qm "Rondas: gana quien llega a 30" && git log --oneline | head -3
14c97cb Rondas: gana quien llega a 30
168c41d Contrato: rondas
1b2305d Servidor MCP del repo y sugerencias
```

`git diff --stat` es tu primera revisión: si aparece `tests/` o un archivo que la tarea no pedía, algo se salió del encargo.

### Paso 6 — Unir

De vuelta en `main`, une las dos ramas, una tras otra:

```console
$ cd ../luciernagas
$ git merge limite
Updating 1b2305d..3b94671
Fast-forward
 src/motor.ts         |  5 ++++-
 src/servidor.ts      |  5 ++++-
 tests/limite.test.ts | 12 ++++++++++++
 3 files changed, 20 insertions(+), 2 deletions(-)
 create mode 100644 tests/limite.test.ts
$ git merge --no-edit ronda
Auto-merging src/motor.ts
Auto-merging src/servidor.ts
Merge made by the 'ort' strategy.
 public/index.html   |  6 ++++++
 src/motor.ts        | 14 ++++++++++++++
 src/servidor.ts     |  7 ++++++-
 tests/ronda.test.ts | 24 ++++++++++++++++++++++++
 4 files changed, 50 insertions(+), 1 deletion(-)
 create mode 100644 tests/ronda.test.ts
```

La primera es un *fast-forward*: `main` no había cambiado, así que solo avanza. La segunda necesita un commit de merge, y git junta los cambios de `motor.ts` y `servidor.ts` porque están en zonas distintas (`Auto-merging`).

Que git una sin conflictos no significa que el resultado funcione: dos cambios correctos por separado pueden romperse juntos. Por eso, pruebas otra vez, ya con todo:

```console
$ bun test 2>&1 | tail -3
 0 fail
 1 snapshots, 54 expect() calls
Ran 13 tests across 5 files. [5.00ms]
$ git log --oneline --graph | head -8
*   81d865d Merge branch 'ronda'
|\  
| * 14c97cb Rondas: gana quien llega a 30
| * 168c41d Contrato: rondas
* | 3b94671 Límite de jugadores: una luciérnaga por color
* | acaa318 Contrato: límite de jugadores
|/  
* 1b2305d Servidor MCP del repo y sugerencias
```

Las 13 pruebas son las 9 de antes, la del límite y las 3 de las rondas. Para verlo en marcha, arranca el servidor y conecta 9 jugadores a la vez con [`nueve.ts`](nueve.ts):

```console
$ PUERTO=4399 bun src/servidor.ts >/dev/null &
$ sleep 1
$ bun ../../exercises/06-en-paralelo/nueve.ts
b0 cerrado 1013 La partida está llena
{"ok":true,"jugadores":8}
$ kill %1
```

Se queda fuera `b0` y no `b8`: las 9 conexiones salen a la vez y el servidor las recibe en el orden en que llegan.

### Paso 7 — Recoger

Los worktrees son de usar y tirar. Quítalos y borra las ramas, que ya están en `main`:

```console
$ git worktree remove ../luciernagas-limite && git worktree remove ../luciernagas-ronda
$ git branch -d limite ronda
Deleted branch limite (was 3b94671).
Deleted branch ronda (was 14c97cb).
$ git worktree list
/home/ana/ingenieria-agentes/lab/luciernagas 81d865d [main]
```

`git branch -d` (con `d` minúscula) solo borra una rama si ya está unida: si te olvidaste de un merge, se niega. `git worktree remove` también se niega si en la carpeta hay cambios sin commit.

## Verifica

```console
$ cd ../..
$ bash exercises/06-en-paralelo/check.sh
```

El check no necesita el modelo: comprueba que cada contrato es un commit solo con pruebas, que hubo un merge, que las 13 pruebas pasan en `main` y el servidor compila, y que los worktrees y las ramas se recogieron.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐⭐ **Un conflicto a propósito.** Crea dos worktrees y pide en los dos un cambio en `/salud` de `src/servidor.ts`: en uno, que devuelva también cuántas luces hay; en el otro, el nombre del que va primero. Une las dos ramas. ¿Qué dice git? Resuelve el conflicto tú, o pídeselo al agente en `main`, y comprueba el resultado con las pruebas.
2. ⭐⭐ **¿Cuántos a la vez?** Lanza tres o cuatro agentes con tareas pequeñas. ¿En qué momento dejas de poder revisar lo que hacen? Apunta cuánto tardas en revisar cada rama: el cuello de botella deja de ser el agente.
3. ⭐⭐⭐ **Sin ti en medio.** Usa `herdr agent prompt` y `herdr agent wait` para mandar el encargo a los dos agentes desde un script y esperar a que terminen (`herdr --skill` explica la API). ¿Qué te falta para fiarte del resultado sin mirarlo? Lo verás en el 07.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `git merge` se detiene con `CONFLICT (content): Merge conflict in src/servidor.ts`. El archivo tiene las dos versiones entre `<<<<<<<`, `=======` y `>>>>>>>`; deja una línea que haga las dos cosas, `git add src/servidor.ts` y `git commit --no-edit`.
- **2.** Más agentes no rinden más si cada rama pide tu revisión. Lo que escala es revisar menos código y más pruebas: contratos claros y un check que lo diga.
- **3.** `herdr agent list` te da los nombres; `herdr agent prompt <agente> "…" --wait --until done`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Si algo quedó a medias: `git worktree list` dice qué carpetas siguen registradas, `git worktree remove --force <carpeta>` las quita y `git worktree prune` olvida las que borraste a mano. El repo del juego sigue en el 07.

## Resumen

| Pieza | Para qué |
|---|---|
| `git worktree add ../x -b rama` | Otra carpeta y otra rama del mismo repo: un agente por carpeta |
| Tareas que no se cruzan | Elegirlas es tu trabajo; si cambian las mismas líneas, el merge choca |
| Un contrato por rama | Cada agente sabe cuándo ha terminado, y tú también |
| Verde por separado, verde junto | Un merge limpio no garantiza que funcione: pruebas otra vez |
| herdr | Ver de un vistazo qué agente trabaja, cuál espera y cuál terminó |
| `git worktree remove` y `git branch -d` | Recoger: solo se borra lo que ya está unido |
