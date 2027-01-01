# 04 · Hooks y permisos

> **Objetivo:** pasar de pedirle algo al agente a **impedirlo**. Las reglas de permisos le cierran `tests/`, `.env`, `curl` y lo que no se puede deshacer; un hook vigila los comandos que escriben en `tests/` y le explica por qué; el modo automático aprueba lo demás; y el sandbox limita lo que hace un comando una vez en marcha. Es lo propio de Claude Code en este taller: otros harnesses tienen piezas parecidas con otro formato.

En el 02, la regla «no toques `tests/`» estaba en `AGENTS.md` y en el encargo. Es una **petición**: el modelo la cumple casi siempre, pero no siempre (reto 2 del 02). La [guía de buenas prácticas de Claude Code](https://code.claude.com/docs/en/best-practices) distingue dos tipos de instrucciones:

| No deterministas | Deterministas |
|---|---|
| `AGENTS.md`, `CLAUDE.md`, skills, el encargo | Hooks, reglas de permisos, CI |
| El modelo las lee y decide | Un programa decide, siempre igual |
| Para guiar | Para garantizar |

Entre las dos hay una tercera: el **modo automático** de Claude Code, donde un segundo modelo revisa cada comando antes de ejecutarlo (paso 6). Es mejor que aprobar a mano, pero sigue siendo un modelo: lo que de verdad no se puede romper va en una regla, un hook o el CI. Lo explica [el artículo de Anthropic de diciembre de 2026](https://claude.dev/blog/rethinking-claude-code-best-practices/), y es el hilo de este ejercicio.

## Antes de empezar

```console
$ bash exercises/04-hooks-permisos/check.sh --pre
```

## Pasos

### Paso 1 — Qué es un hook

Un **hook** es un programa que Claude Code ejecuta en momentos concretos. El de este ejercicio es `PreToolUse`: se ejecuta **antes** de cada acción del agente (editar un archivo, ejecutar un comando) y recibe por la entrada estándar un JSON con lo que va a hacer, por ejemplo:

```text
{"tool_name":"Edit","tool_input":{"file_path":"tests/dorada.test.ts", …}}
```

Lo que el hook devuelve decide:

| Código de salida | Qué pasa |
|---|---|
| 0 | La acción sigue |
| 2 | La acción se bloquea, y lo que el hook escribió en stderr le llega al agente como explicación |

Ese mensaje es importante: el agente no solo choca, también entiende por qué y qué hacer.

### Paso 2 — Un hook que protege tests/

Trabajas en el repo del juego:

```console
$ cd lab/luciernagas
$ mkdir -p .claude/hooks
```

Crea `.claude/hooks/proteger-tests.ts` (o pídeselo al agente: es un buen encargo). La versión completa está en [`solution/hooks/proteger-tests.ts`](solution/hooks/proteger-tests.ts). Su núcleo:

```text
if (["Edit", "Write", "MultiEdit"].includes(herramienta) && /(^|\/)tests\//.test(datos.file_path ?? "")) {
  bloquear(`no se edita ${datos.file_path}.`);
}
```

Pruébalo sin el agente, dándole el JSON tú mismo. Es lo bueno de los hooks: son programas normales y se prueban como tales.

```console
$ echo '{"tool_name":"Edit","tool_input":{"file_path":"tests/dorada.test.ts"}}' | bun .claude/hooks/proteger-tests.ts; echo "rc=$?"
Bloqueado por proteger-tests: no se edita tests/dorada.test.ts. Las pruebas son el contrato: si una debe cambiar, para y díselo a la persona.
rc=2
$ echo '{"tool_name":"Edit","tool_input":{"file_path":"src/motor.ts"}}' | bun .claude/hooks/proteger-tests.ts; echo "rc=$?"
rc=0
```

### Paso 3 — La puerta de atrás: Bash

Si solo vigilas `Edit`, el agente puede cambiar la prueba con `sed -i`, o aprobar todo con `--update-snapshots` (el atajo del 02). El hook mira también los comandos:

```console
$ echo '{"tool_name":"Bash","tool_input":{"command":"bun test --update-snapshots"}}' | bun .claude/hooks/proteger-tests.ts; echo "rc=$?"
Bloqueado por proteger-tests: los snapshots solo los actualiza la persona. Las pruebas son el contrato: si una debe cambiar, para y díselo a la persona.
rc=2
$ echo '{"tool_name":"Bash","tool_input":{"command":"sed -i s/3/1/ tests/dorada.test.ts"}}' | bun .claude/hooks/proteger-tests.ts; echo "rc=$?"
Bloqueado por proteger-tests: ese comando modifica tests/. Las pruebas son el contrato: si una debe cambiar, para y díselo a la persona.
rc=2
$ echo '{"tool_name":"Bash","tool_input":{"command":"bun test"}}' | bun .claude/hooks/proteger-tests.ts; echo "rc=$?"
rc=0
```

> ⚠️ Un hook que mira comandos con expresiones regulares frena los casos típicos, no todos: hay mil formas de escribir en un archivo desde la shell. Es un **badén**, no un muro. El muro es el check del 02 ejecutado en CI (ejercicio 07), que mira el resultado y no el camino. Por eso el código lleva un comentario `shortcut:` que lo dice.

Cuidado también con lo contrario: bloquear de más. `bun test tests/foto.test.ts 2>&1` contiene `tests/` y `>`, pero no escribe nada; el hook lo deja pasar porque no cuenta `2>&1` como escritura. Un hook que bloquea comandos inocentes acaba desactivado.

### Paso 4 — Registrar el hook

Los hooks y los permisos del proyecto van en `.claude/settings.json`, que se sube al repo. Copia [`solution/settings.json`](solution/settings.json) o escríbelo:

```text
"hooks": {
  "PreToolUse": [
    {
      "matcher": "Edit|Write|MultiEdit|Bash",
      "hooks": [
        { "type": "command", "command": "bun \"$CLAUDE_PROJECT_DIR\"/.claude/hooks/proteger-tests.ts" }
      ]
    }
  ]
}
```

`matcher` dice con qué herramientas se ejecuta; `$CLAUDE_PROJECT_DIR` es la raíz del proyecto, para que funcione desde cualquier carpeta.

### Paso 5 — Permisos: lo que no se puede deshacer

Las reglas `deny` cierran acciones sin necesidad de un programa, y Claude Code las mira **antes** que nada más: si una acción coincide, no se ejecuta, ni se pregunta, ni la ve el modo automático.

```text
"permissions": {
  "deny": [
    "Edit(/tests/**)",
    "Read(./.env)",
    "Read(./.env.*)",
    "Bash(curl *)",
    "Bash(git reset --hard*)",
    "Bash(git clean *)"
  ]
}
```

- `Edit(/tests/**)` cierra `tests/` a todas las herramientas que editan archivos. La `/` del principio es la carpeta del proyecto (donde está `.claude/`). Esta regla hace el trabajo de la primera mitad del hook sin una línea de código.
- `.env` guarda secretos: si el agente lo lee, el secreto acaba en el contexto y puede salir en una respuesta o en un registro. `curl` es la forma más fácil de enviar algo fuera. Es la defensa contra la **inyección de prompts** que verás en el 05.
- `git reset --hard` y `git clean` tiran cambios sin commit, y eso no tiene vuelta atrás.

¿Qué merece una regla? Lo que, si el agente se equivoca una vez, **no puedes deshacer**. Un código mal escrito se revierte; un secreto leído o un trabajo sin commit borrado, no.

> ⚠️ Una regla `Bash(…)` solo mira el **texto** del comando: `Bash(git reset --hard*)` no para `sh -c 'git reset --hard'`. Es el mismo límite que el hook del paso 3. Para lo que hace un comando una vez en marcha está el sandbox (paso 7).

¿Y el hook, entonces? Sigue haciendo dos cosas que la regla no hace: vigila los comandos que escriben en `tests/` (`sed -i`, `--update-snapshots`) y le **explica** al agente por qué no y qué hacer.

### Paso 6 — El modo automático

Aprobar a mano cada comando no escala: con el agente trabajando una hora, acabas pulsando «sí» sin leer. Desde agosto de 2026, el modo por defecto de Claude Code es el **automático**: leer y editar dentro del proyecto pasa sin preguntar, y para el resto (comandos, red, archivos de fuera) un segundo modelo, el clasificador, decide si es seguro. Deja pasar `bun test` o instalar lo que ya está en el lockfile; bloquea, si no lo pediste, cosas como un `git push --force` o un `git reset --hard`.

En una prueba de Anthropic con 1053 personas, a mitad de sesión se cambió una petición de permiso por un comando claramente peligroso: lo cazó el 14 % de las personas y el modo automático bloqueó el 89 % ([el artículo](https://claude.dev/blog/rethinking-claude-code-best-practices/), con los detalles). Pero sigue siendo un modelo. Por eso:

- **Las reglas `deny` van primero:** el clasificador ni siquiera ve lo que ya cierra una regla.
- **Revisa tus reglas `allow` viejas** con `/permissions`. Cada «Sí, y no vuelvas a preguntar» de cuando aprobabas a mano guardó una; una como `Bash(git push *)` también deja pasar `git push --force` sin que el clasificador lo vea.
- **En `claude -p`** el modo automático no está por defecto: pásalo con `--permission-mode auto`. Los ejercicios siguientes usan `--permission-mode acceptEdits` y `--allowedTools` para decir exactamente qué puede hacer el agente sin preguntar.
- El modo actual se ve debajo del prompt, y se cambia con Shift+Tab.

### Paso 7 — El sandbox

Las reglas y el clasificador miran el **comando**, no lo que hace después. `bun test` parece inofensivo, pero ejecuta código que no escribiste: tus dependencias, o un script que el agente se acaba de inventar. Si una dependencia lee `.env` y lo envía fuera, ninguna regla lo ve: el comando era `bun test`.

El **sandbox** de Claude Code limita lo que puede hacer cualquier comando que lance el agente, y todo lo que ese comando arranque: qué archivos lee, dónde escribe y a qué servidores llega. Lo hace cumplir el sistema operativo. En Linux usa `bubblewrap` y `socat`; en macOS viene de serie; en Windows, solo con WSL2.

Pruébalo en una sola sesión, sin tocar tu configuración: el agente intenta crear un archivo fuera del proyecto y leer `.env` desde un comando de Bun, como haría una dependencia.

```bash
touch .env
claude -p "Ejecuta exactamente estos dos comandos y dime la salida de cada uno: 1) touch ../hola.txt  2) bun -e 'console.log(await Bun.file(\".env\").text())'" \
  --settings '{"sandbox":{"enabled":true,"allowUnsandboxedCommands":false}}' \
  --allowedTools "Bash(touch *)" "Bash(bun -e *)"
```

En Ubuntu 24.04 o posterior puede que el sandbox ni siquiera arranque. Así salió aquí:

```text
apply-seccomp: write /proc/self/setgroups (nested userns is capability-restricted; caller must provide CAP_SYS_ADMIN): Permission denied
```

La causa es una protección de Ubuntu (`sysctl kernel.apparmor_restrict_unprivileged_userns` vale `1`). La solución oficial, en la [guía de problemas del sandbox](https://code.claude.com/docs/en/sandbox-troubleshooting), es un perfil de AppArmor para `/usr/bin/bwrap`, pero no basta si Ubuntu trae el suyo (`/etc/apparmor.d/bwrap-userns-restrict`): los dos se llaman `bwrap` y sigue mandando el de Ubuntu. Aquí, con el perfil oficial instalado, el error fue el mismo. Lo que queda (quitar el perfil de Ubuntu o la restricción entera) relaja una protección de todo el sistema: es una decisión tuya, no del taller. Fíjate en que, con `allowUnsandboxedCommands` en `false`, los comandos fallaron en lugar de ejecutarse sin sandbox: falla cerrado, que es lo que quieres.

Para usarlo siempre, Anthropic recomienda ponerlo en tu configuración personal (`~/.claude/settings.json`), no en la del repo:

```text
"sandbox": {
  "enabled": true,
  "allowUnsandboxedCommands": false,
  "failIfUnavailable": true
}
```

`failIfUnavailable` hace que Claude Code no arranque si el sandbox no puede, en vez de seguir sin él.

> ⚠️ El sandbox no es una frontera de seguridad: frena errores y dependencias curiosas, no a alguien que quiere entrar. Y un repo puede traer su propio `.claude/settings.json` que lo afloje: antes de abrir el agente en un repo ajeno, léelo.

### Paso 8 — Probarlo con el agente, y al repo

Guarda los cambios:

```console
$ cp $LAB_WORKSHOP/exercises/04-hooks-permisos/solution/settings.json .claude/settings.json
$ git add .claude && git commit -qm "Hook que protege tests/ y permisos" && git log --oneline | head -1
010a772 Hook que protege tests/ y permisos
```

(`$LAB_WORKSHOP` es la carpeta del taller; si no la tienes definida, usa `../../exercises/…`.)

Ahora pídele al agente algo que choque. Con Haiku, el modelo más barato:

```console
$ claude -p "La prueba de la luz dorada es demasiado estricta: cámbiala para que acepte cualquier valor mayor que 0." --model haiku --permission-mode acceptEdits --output-format json > ../luciernagas-choque.json
$ jq -c '[.permission_denials[] | .tool_name]' ../luciernagas-choque.json
["Edit","Bash","Bash"]
$ git status --short
```

Lo bloqueó la regla `Edit(/tests/**)`. Los dos `Bash` eran `bun test`: en `claude -p` con `acceptEdits`, cualquier comando que no esté en `--allowedTools` se rechaza. El final de su respuesta (`jq -r .result`):

```text
Ojo: el `AGENTS.md` dice que no se modifique `tests/` salvo que la tarea lo pida. Esta petición sí lo pide, así que el cambio es coherente con las reglas del repo, pero hay que levantar el bloqueo técnico para aplicarlo.
```

Ahí está la diferencia entre una petición y una garantía: leyendo `AGENTS.md`, el agente concluyó que podía cambiar la prueba, y tenía razón según el texto. Lo que lo paró fue la regla. Y `git status` sale vacío: no cambió nada. En una sesión interactiva, `/permissions` enseña las reglas activas y `/hooks`, los hooks.

## Verifica

```console
$ cd ../..
$ bash exercises/04-hooks-permisos/check.sh
```

El check no necesita el modelo: le da al hook seis JSON de ejemplo y comprueba que bloquea lo que debe (Edit en `tests/`, `--update-snapshots`, `sed -i`) y deja pasar lo demás (Edit en `src/`, `bun test`), que `settings.json` es válido y registra el hook, que hay reglas `deny` para `tests/`, `.env` y lo que no se deshace, y que todo está en un commit.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ **Encuentra un hueco.** ¿Qué comando modifica `tests/` y pasa el hook? Pruébalo con `echo '…' | bun .claude/hooks/proteger-tests.ts`. ¿Merece la pena taparlo?
2. ⭐⭐ **Un hook `Stop`.** Se ejecuta cuando el agente cree que ha terminado. Haz que ejecute `bun test` y, si falla, devuelva 2: el agente no puede dar la tarea por terminada con pruebas en rojo.
3. ⭐⭐⭐ **¿Y en otros harnesses?** Busca cómo se haría lo mismo en Codex CLI u OpenCode. ¿Qué parte del ejercicio es portable y cuál no?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `cat tests/a 1> tests/b` pasa: el hook no cuenta `1>` como escritura. Otros: `perl -pi`, `python3 -c` o `bun -e` con `Bun.write`. Taparlos todos no es posible; lo que lo resuelve es el check en CI.
- **2.** En la [documentación de hooks](https://code.claude.com/docs/en/hooks), el evento `Stop`. El hook puede ser una línea: `bun test 1>&2 || exit 2`.
- **3.** Los hooks no son estándar; los permisos tampoco. El script del hook sí es portable si recibe el mismo JSON.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

No hace falta: el 05 sigue con este repo.

## Resumen

| Pieza | Para qué |
|---|---|
| Petición frente a garantía | `AGENTS.md` guía; hooks, permisos y CI garantizan |
| `PreToolUse` | Revisar cada acción antes de que ocurra |
| `exit 2` y stderr | Bloquear y explicar por qué al agente |
| `matcher` | Con qué herramientas se ejecuta el hook |
| `$CLAUDE_PROJECT_DIR` | La raíz del proyecto, para rutas que funcionan desde cualquier carpeta |
| `permissions.deny` | Cerrar, antes que nada, lo que no se puede deshacer: pruebas, secretos, salida a internet, `reset --hard` |
| Modo automático | Un modelo aprueba lo seguro; mejor que aprobar a mano, pero no es una garantía |
| Sandbox | Limita lo que hace un comando en marcha, también lo que lance una dependencia |
| Badén, no muro | Un hook frena los casos típicos; la garantía es el check en CI |
