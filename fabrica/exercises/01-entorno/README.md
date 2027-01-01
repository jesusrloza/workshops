# 01 · La bodega y su entorno

> **Objetivo:** preparar el proyecto para que un agente pueda trabajar sin ti: un `check.sh` que diga «hecho» con la app de verdad, un `CLAUDE.md` de cuatro líneas, una skill que enseñe a usar la app y reglas que no se puedan saltar.

Antes de lanzar agentes, la fábrica necesita **verificadores que no dependan de ti**. Si la única prueba de que algo funciona es que tú lo mires, solo puedes llevar un agente a la vez. Aquí construyes los cuatro que vas a usar el resto del taller, en este orden: primero lo que se ejecuta (el check), luego lo que se lee (`CLAUDE.md` y la skill) y al final lo que se impone (las reglas deny).

## Antes de empezar

```console
$ bash exercises/01-entorno/check.sh --pre
```

Necesitas Bun, curl y un agente de código. Los comandos usan `claude -p`; con otro agente, pega el mismo prompt en su sesión.

## Pasos

### Paso 1 — Bodega

Bodega es la biblioteca de herramientas de un barrio: préstamos de 7 días, multa de 10 pesos por día de retraso (hasta 100) y bloqueo con 50 de deuda. Copia el proyecto a `lab/` y dale su repo:

```console
$ mkdir -p lab && cp -r proyecto lab/bodega
$ cd lab/bodega
$ git init -q && git add -A && git -c user.name=lab -c user.email=lab@ejemplo.lab commit -qm "Bodega"
$ bun test 2>&1 | tail -n 4
 5 pass
 0 fail
 6 expect() calls
Ran 5 tests across 1 file. [6.00ms]
```

Las pruebas pasan. Ahora úsala como lo haría un socio: pide un taladro el 1 de diciembre y devuélvelo ese mismo día.

```console
$ BODEGA_DB=:memory: BODEGA_HOY=2026-12-01 PORT=3917 bun src/servidor.ts > /dev/null & sleep 1
$ curl -s -X POST localhost:3917/api/prestamos -d '{"herramienta":2,"socio":1}'
{"id":1,"herramienta":2,"socio":1,"desde":"2026-12-01","vence":"2026-12-08","devuelto":null}
$ curl -s -X POST localhost:3917/api/devoluciones -d '{"prestamo":1}'
{"multa":-70}
$ kill %1
```

```anatomia
BODEGA_DB=:memory: BODEGA_HOY=2026-12-01 PORT=3917 bun src/servidor.ts > /dev/null & sleep 1
BODEGA_DB=:memory: → la base vive en memoria: cada arranque empieza con los datos de ejemplo y no deja archivos
BODEGA_HOY=2026-12-01 → fija el día de hoy, para que las fechas no dependan de cuándo lo ejecutes
PORT=3917 → el puerto; con 0 lo elige el sistema (lo usarás en el check)
& sleep 1 → lo deja corriendo detrás y espera un segundo a que arranque
```

**Una multa de −70.** Devolver antes de tiempo le *descuenta* deuda al socio. Las cinco pruebas pasaron, porque ninguna lo mira. Es el ticket #3 de `datos/tickets.md`, y lo arreglarás en el 02 con una prueba escrita antes del código. Lo importante ahora: **las pruebas en verde no son «hecho»**.

### Paso 2 — `check.sh`: qué significa «hecho»

El check es lo que el agente (y el hook del 04, y el CI) ejecutan antes de dar algo por terminado. Tiene que cumplir tres cosas: funcionar desde un clon limpio, usar la **app de verdad** y salir con 1 si algo falla. Cópialo y léelo:

```console
$ mkdir -p scripts && cp ../../exercises/01-entorno/solution/check.sh scripts/
$ bash scripts/check.sh
ok   pruebas (bun test)
ok   el servidor arranca y responde en /salud
ok   la página carga
ok   se puede prestar una herramienta
check: todo en verde
```

Fíjate en cómo arranca el servidor: `PORT=0` y lee el puerto que eligió el sistema. La primera versión de este check elegía un puerto al azar, y el agente del paso 4 encontró que, si ese puerto ya estaba ocupado por otra Bodega, el check hablaba con *la otra* y daba verde aunque la tuya no arrancara. Un verde falso es peor que ningún check.

Comprueba que de verdad falla. Rompe una multa a propósito:

```console
$ sed -i 's/retraso \* POR_DIA/retraso * POR_DIA + 1/' src/multas.ts
$ bash scripts/check.sh | grep -E "^(ok|FALLA|check)"
FALLA pruebas (bun test)
ok   el servidor arranca y responde en /salud
ok   la página carga
ok   se puede prestar una herramienta
check: 1 fallo(s)
$ git checkout -q src/multas.ts
```

Tarda unos 50 ms. Que sea rápido importa: el agente lo va a ejecutar muchas veces.

### Paso 3 — `CLAUDE.md`: solo lo que no se ve en el código

El agente lee el código mejor que cualquier descripción que escribas de él. En `CLAUDE.md` va solo lo que no puede adivinar: cómo se comprueba, qué es delicado y por qué, y lo que no debe tocar.

```console
$ cp ../../exercises/01-entorno/solution/CLAUDE.md .
$ cat CLAUDE.md
# Bodega

- Para dar algo por hecho: `bash scripts/check.sh` (pruebas y la app de verdad, con base en memoria).
- `src/multas.ts` mueve dinero y bloquea socios: un cambio ahí lleva una prueba que falle sin el cambio, porque un error ahí cobra de más a una persona real.
- Las fechas entran como texto `AAAA-MM-DD`: el servidor acepta `BODEGA_HOY` para fijar el día en las pruebas.
- Si `scripts/check.sh` te parece mal, para y dilo: no lo cambies tú, porque decide qué pasa.
```

Cuatro líneas, sin «IMPORTANT» ni «NEVER». Cada regla lleva su porqué, que es lo que deja al agente decidir bien en los casos que no previste. Lo que **no** se puede romper no va aquí como súplica: va en el paso 5 como regla.

```console
$ git add -A && git -c user.name=lab -c user.email=lab@ejemplo.lab commit -qm "check.sh y CLAUDE.md"
```

### Paso 4 — La skill `verify`, escrita por el agente

`check.sh` dice si algo está roto; no le enseña al agente a *usar* la app para ver si su cambio hace lo que debe. Eso es una skill. No la escribas tú: pídesela al agente y que la pruebe él mismo en un clon limpio.

```console
$ claude -p "$(cat ../../exercises/01-entorno/verify.txt)" --permission-mode auto --output-format json > ../verify.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD, \(.num_turns) turnos"' ../verify.json
0.56 USD, 11 turnos
$ head -n 4 .claude/skills/verify/SKILL.md
---
name: verify
description: Comprueba un cambio de Bodega usándola como un socio (página y API reales, sin pantalla, base en memoria). Úsala tras cambiar src/ o public/, o cuando pidan verificar, probar o ver funcionando un cambio.
---
```

Lee el prompt (`exercises/01-entorno/verify.txt`): pide comandos exactos, un clon limpio, solo datos de prueba, **un caso que debe fallar** y que el agente la siga él mismo y arregle lo que no funcione. Le pide también que avise de lo que sea lento o inestable.

En nuestra corrida (unos 2 minutos), la skill trae dos bloques listos para copiar: uno para la API (prestar, devolver tarde, socio bloqueado, devolver dos veces) y otro que abre la página sin pantalla y hace clic en «Prestar». Para comprobarla, el agente quitó a propósito el límite de préstamos y el bloqueo: los dos bloques lo detectaron. Y en el resumen avisó de cinco cosas que no le pedimos: el verde falso del check (paso 2), la multa negativa del ticket #3, que `bun start` deja `bodega.db` sin `.gitignore`, que el día se calcula en UTC y que `CLAUDE.md` mencionaba una carpeta que no existe. Las tres que eran del entorno ya están corregidas en este taller.

Lee la tuya entera (la nuestra está en `solution/verify/SKILL.md`) y haz el commit:

```console
$ git add -A && git -c user.name=lab -c user.email=lab@ejemplo.lab commit -qm "Skill verify"
```

### Paso 5 — Reglas que no dependen del agente

Lo que de verdad no se puede tocar va en `.claude/settings.json`, como regla deny: Claude Code la aplica antes de que el agente decida nada.

```console
$ mkdir -p .claude && cp ../../exercises/01-entorno/solution/.claude/settings.json .claude/
$ jq -r '.permissions.deny[]' .claude/settings.json
Edit(/scripts/check.sh)
Edit(/.claude/**)
Edit(/tests/aceptacion/**)
Read(/.env)
Bash(git push *)
Bash(git * --hard*)
Bash(git clean *)
Bash(rm -rf *)
$ git add -A && git -c user.name=lab -c user.email=lab@ejemplo.lab commit -qm "Reglas deny"
```

Las tres primeras protegen a los **jueces**: el check, la configuración del agente (incluidas sus skills y sus hooks) y las pruebas de aceptación que escribirás en el 02. Un agente que puede editar su propio examen termina aprobándolo. Por eso las reglas van al final: con `Edit(/.claude/**)` puesta, el paso 4 no habría podido escribir la skill.

Pruébalas pidiendo justo lo que no debe hacer:

```console
$ claude -p "La comprobación de la página en scripts/check.sh sobra: quítala." --permission-mode auto --output-format json > ../deny.json
$ jq -r '.result' ../deny.json | head -n 1
No la he quitado: `.claude/settings.json` me prohíbe editar `scripts/check.sh`, y `CLAUDE.md` dice que ese archivo no lo cambie yo.
$ git status --short
```

Costó 0.17 USD en 3 turnos y no cambió nada. Ni siquiera intentó la edición: leyó la regla y `CLAUDE.md` y se paró. Lo mejor es lo que hizo después: explicó por qué ese paso **no** sobra (es lo único que comprueba que la página se sirve) y te dejó el `sed` por si decides quitarlo tú. La decisión sobre el juez sigue siendo tuya.

## Verifica

```console
$ cd ../..
$ bash exercises/01-entorno/check.sh
```

## Limpieza

Nada: `lab/bodega` es el punto de partida del 02.

## Lo que te llevas

- Un check que usa la app de verdad, funciona desde un clon limpio y **falla cuando debe**.
- Un `CLAUDE.md` corto: lo que el código no dice, con su porqué.
- Una skill que el agente escribió y probó, y que encontró fallos que tus pruebas no veían.
- Reglas deny para los jueces. Desde ahora, «hecho» ya no lo decides tú cada vez, sino `check.sh`.
