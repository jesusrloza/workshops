# 03 · Una skill propia

> **Objetivo:** enseñarle al agente una tarea que no hace todos los días, sin cargarla en cada conversación. Escribes una **skill**: una carpeta con un `SKILL.md` (cuándo y cómo) y un script que hace el trabajo y dice pasa o falla. Es un estándar abierto: sirve en Claude Code, Codex, OpenCode y otros.

En el 01, `AGENTS.md` quedó corto a propósito: se carga entero en **cada** conversación. ¿Y lo que solo hace falta a veces, como medir si el servidor aguanta carga? Si va en `AGENTS.md`, ocupa contexto en todas las tareas, incluida la de cambiar un color. Si no va en ningún sitio, el agente improvisa una medición distinta cada vez.

Las skills resuelven eso con **carga progresiva** ([especificación](https://agentskills.io/specification)):

| Nivel | Qué | Cuándo se carga | Tamaño |
|---|---|---|---|
| 1 | `name` y `description` del frontmatter | Al empezar, las de todas las skills | ~100 tokens por skill |
| 2 | El cuerpo de `SKILL.md` | Cuando el agente decide que la tarea la necesita | < 5000 tokens (menos de 500 líneas) |
| 3 | `scripts/`, `references/`, `assets/` | Solo si las instrucciones lo piden | Lo que haga falta |

El agente solo ve la `description` hasta que la necesita. Por eso es la línea más importante de la skill: es lo que usa para decidir si la carga.

## Antes de empezar

```console
$ bash exercises/03-skill-propia/check.sh --pre
```

## Pasos

### Paso 1 — ¿AGENTS.md o skill?

Una regla práctica para decidir dónde va cada cosa:

| Va en `AGENTS.md` | Va en una skill |
|---|---|
| Lo que hace falta en casi todas las tareas | Lo que hace falta en algunas |
| Comandos de verificar y reglas con su porqué | Procedimientos con varios pasos: medir, desplegar, preparar una versión |
| Unas líneas | Puede ser largo, con scripts y referencias |

La tarea de este ejercicio: **«¿aguanta el servidor N jugadores?»**. El servidor envía una foto del prado cada 50 ms; si el bucle se retrasa, el juego da tirones. Medirlo bien tiene su método (arrancar el servidor, conectar jugadores falsos, medir los intervalos, leer el p99) y no hace falta en el día a día. Es una skill.

Trabajas en el repo del juego:

```console
$ cd lab/luciernagas
```

### Paso 2 — El script: algo que dice pasa o falla

Las instrucciones de una skill orientan al agente, pero el trabajo de verdad lo hace mejor un **script**: hace lo mismo cada vez, cuesta pocos tokens y devuelve un resultado que se puede comprobar. Lauren Tan lo hace con todas sus skills: lo que se puede hacer igual cada vez sale de las instrucciones y entra en un script o una pequeña CLI dentro de la skill, y el modelo solo decide lo que necesita criterio ([sesión con Matt Pocock, 20:16](https://www.youtube.com/watch?v=6hxp0SpGxz8&t=1216s)). Las skills de Claude Code viven en `.claude/skills/<nombre>/`:

```console
$ mkdir -p .claude/skills/partida-de-prueba/scripts
```

Pídele el script al agente. El encargo dice qué medir, cómo usarlo y qué devolver:

```text
Escribe .claude/skills/partida-de-prueba/scripts/partida.ts (Bun, sin dependencias).
Arranca src/servidor.ts con PUERTO=0 y lee de su primera línea el puerto que le tocó.
Conecta --jugadores N jugadores falsos por WebSocket que cambian de dirección cada segundo.
Durante --segundos S, mide el intervalo entre fotos que recibe cada uno.
Imprime p50, p99 y máximo en ms; con --json, una línea JSON.
Sale con 1 si el p99 supera --umbral (75 ms por defecto) y con 2 si los argumentos están mal.
```

Una versión que lo cumple está en [`solution/partida-de-prueba/scripts/partida.ts`](solution/partida-de-prueba/scripts/partida.ts). Pruébalo:

```console
$ bun .claude/skills/partida-de-prueba/scripts/partida.ts --jugadores 20 --segundos 5
Partida de prueba: 20 jugadores, 5 s, 98 fotos por jugador
Intervalo entre fotos: p50 50.5 ms · p99 51.5 ms · máx 52 ms
✔ p99 dentro del umbral (75 ms)
```

Una foto cada ~50 ms, como debe ser. Comprueba que también sabe decir que no. Con un umbral imposible:

```console
$ bun .claude/skills/partida-de-prueba/scripts/partida.ts --jugadores 20 --segundos 3 --umbral 50; echo "rc=$?"
Partida de prueba: 20 jugadores, 3 s, 59 fotos por jugador
Intervalo entre fotos: p50 50.6 ms · p99 51.4 ms · máx 52.4 ms
✘ p99 por encima del umbral (50 ms)
rc=1
```

Y con mucha carga:

```console
$ bun .claude/skills/partida-de-prueba/scripts/partida.ts --jugadores 300 --segundos 5; echo "rc=$?"
Partida de prueba: 300 jugadores, 5 s, 99 fotos por jugador
Intervalo entre fotos: p50 50.2 ms · p99 168.8 ms · máx 321.7 ms
✘ p99 por encima del umbral (75 ms)
rc=1
```

La mediana sigue en 50 ms, pero el 1 % más lento llega a 169 ms y una foto tardó 322: tirones visibles. Ojo con la conclusión: los 300 jugadores falsos corren en la misma máquina, y cada uno decodifica 20 fotos por segundo con 300 jugadores dentro. Parte del retraso puede ser del medidor, no del servidor. Saber eso también es parte de la skill: lo apuntarás en el paso 3. (En 10b se separan las dos cosas, y se ve qué le hace al p99 un recolector de basura.)

### Paso 3 — SKILL.md: cuándo y cómo

`SKILL.md` empieza con un **frontmatter**: unas líneas de YAML entre dos `---`. El estándar pide dos campos:

```text
---
name: partida-de-prueba
description: Mide si el servidor de Luciérnagas aguanta carga. […] Úsala cuando…
---
```

| Campo | Reglas del estándar |
|---|---|
| `name` | 1–64 caracteres: minúsculas, números y guiones; sin guion al principio ni al final, ni dos seguidos; igual que el nombre de la carpeta |
| `description` | 1–1024 caracteres: qué hace y cuándo usarla |

La `description` decide si la skill se usa. Compara:

| Descripción | Problema |
|---|---|
| `Ayuda con pruebas.` | ¿Qué pruebas? ¿Cuándo? El agente no la relacionará con «¿aguanta 50 jugadores?» |
| `Mide si el servidor de Luciérnagas aguanta carga. […] Úsala cuando pregunten si el servidor aguanta N jugadores, si un cambio lo hizo más lento, o antes de dar por terminado un cambio en src/servidor.ts o en avanzar().` | Dice qué hace, con las palabras que usaría quien la necesita, y en qué situaciones |

El cuerpo es para cuando ya se cargó: cómo ejecutar el script, cómo leer el resultado (incluida la advertencia sobre el medidor del paso 2) y cómo informar. Escríbelo con el agente o parte de [`solution/partida-de-prueba/SKILL.md`](solution/partida-de-prueba/SKILL.md). Su sección central, «Cómo leer el resultado»:

```text
- **p50 ≈ 50 ms** es lo normal: una foto por avance.
- **p99 por encima del umbral o máximo por encima de 100 ms:** el bucle se retrasa. Se nota en pantalla.
- **Una sola medida no dice nada.** Para comparar, mide antes y después del cambio con los mismos parámetros, dos o tres veces cada uno.
- **Con cientos de jugadores, el medidor también trabaja:** los bots corren en la misma máquina que el servidor y cada uno decodifica todas las fotos. Si el p99 sube, repite con menos jugadores y más segundos antes de culpar al servidor.
```

```console
$ find .claude -type f
.claude/skills/partida-de-prueba/scripts/partida.ts
.claude/skills/partida-de-prueba/SKILL.md
```

### Paso 4 — Que el agente la use

Abre el agente en el juego (`claude`) y pruébala de dos formas:

- **A mano:** escribe `/partida-de-prueba`. En Claude Code, cada skill es también un comando.
- **Sola:** pregunta sin nombrarla. Con `--allowedTools "Bash(bun *)"` le das permiso para ejecutar `bun` sin preguntarte:

```console
$ claude -p "¿El servidor aguanta 50 jugadores?" --allowedTools "Bash(bun *)"
Sí, el servidor aguanta 50 jugadores. Lancé tres partidas de 5 segundos con 50 jugadores falsos y las tres pasan con mucho margen:

| Jugadores | Segundos | p50 | p99 | Máximo | Resultado |
|---|---|---|---|---|---|
| 50 | 5 | 51,2 ms | 52,5 ms | 53,1 ms | pasa |
| 50 | 5 | 51,3 ms | 52,1 ms | 53,3 ms | pasa |
| 50 | 5 | 51,2 ms | 52,5 ms | 53,2 ms | pasa |

Lo más lento fue un p99 de 52,5 ms, cuando el límite es 75 ms. Las fotos llegan a ritmo constante y no hay tirones.

Hay un detalle menor: cada foto llega cada 51 ms en vez de 50, así que salen unas 97 cada 5 segundos en lugar de 100. Ese retraso de 1 ms no crece con la carga. Seguramente viene del temporizador del bucle, aunque no lo he comprobado.

Los jugadores falsos se ejecutan en esta misma máquina y tienen la red local, así que la prueba no mide la latencia de una red real. Tampoco probé con más de 50 jugadores.
```

Nadie le nombró la skill: la encontró por la `description`. Y siguió su cuerpo: tres medidas en lugar de una («una sola medida no dice nada»), la tabla de «Informe» y la advertencia sobre el medidor.

Si en el segundo caso improvisa su propia medición, el problema está en la `description`: no menciona las palabras de la pregunta. Mejórala y vuelve a probar. Es el mismo principio del 01: cuando el agente se equivoca, arreglas lo que lo guía.

### Paso 5 — Portable, y al repo

Codex y OpenCode buscan las skills del proyecto en `.agents/skills/`. Para no tener dos copias, un enlace simbólico:

```console
$ mkdir -p .agents && ln -s ../.claude/skills .agents/skills && ls .agents/skills/partida-de-prueba
scripts
SKILL.md
$ git add .claude .agents && git commit -qm "Skill: partida de prueba" && git log --oneline | head -1
7e7afaa Skill: partida de prueba
```

La skill va en el repo, como `AGENTS.md`: quien clone el juego la tiene, y los cambios en ella se revisan como cualquier otro cambio.

## Verifica

Desde la carpeta del taller:

```console
$ cd ../..
$ bash exercises/03-skill-propia/check.sh
```

El check valida el frontmatter con las reglas de la especificación (`name` y `description`), que el cuerpo sea corto y explique el script, **ejecuta el script** (una partida de 2 segundos que debe devolver JSON, y otra con un umbral imposible que debe fallar), que `AGENTS.md` no cargue la skill entera, que exista `.agents/skills` y que todo esté en un commit.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ **¿Cuántos aguanta?** Pídele al agente que encuentre, con la skill, el número de jugadores a partir del cual el p99 pasa de 75 ms en tu máquina. ¿Repite cada medida o se fía de una sola?
2. ⭐⭐ **Una skill que solo invocas tú.** Algunas tareas no deben empezar solas (por ejemplo, borrar las partidas guardadas). Busca en la [documentación de skills de Claude Code](https://code.claude.com/docs/en/skills) el campo que impide que el agente la cargue por su cuenta y crea una skill `limpiar-lab` que solo se use con `/limpiar-lab`.
3. ⭐⭐ **La skill `verify`.** Claude Code le recuerda al agente seguir una skill llamada `verify` antes de cada commit, y `/verify` crea una si no existe ([el artículo de Anthropic](https://claude.dev/blog/rethinking-claude-code-best-practices/)). Escribe `.claude/skills/verify/SKILL.md` para el juego: cómo arrancarlo, probar como lo haría una persona la parte que cambió, intentar algo que debería fallar y enseñar la salida. ¿Qué parte puede ser un script?
4. ⭐⭐⭐ **El punto ciego de la medida.** Mete un trabajo lento a propósito al principio de `avanzar()`: ordenar 100 000 números al azar en cada avance. Mide con la skill. ¿Lo detecta? Repite con 600 000. ¿Qué cambia, y por qué la primera vez casi no se nota? ¿Qué tendría que medir la skill para verlo antes? Deshaz el cambio al terminar.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Una búsqueda binaria entre 20 y 300. Si se fía de una sola medida, la regla está en la skill, pero quizá no se lee como una orden.
- **2.** `disable-model-invocation: true` en el frontmatter. Es un campo propio de Claude Code: fuera de él, el estándar solo admite `name`, `description`, `license`, `compatibility`, `metadata` y `allowed-tools`.
- **3.** Arrancar el servidor, conectar dos bots y leer una foto del prado ya lo hace el script de `partida-de-prueba`: `verify` puede llamarlo. Lo que queda para el modelo es elegir qué probar según el cambio. Y recuerda que `verify` sigue siendo una instrucción: el agente puede saltársela. Lo que no se salta es el hook `Stop` del 07.
- **4.** El servidor avanza con `setInterval` cada 50 ms. Mientras el trabajo de un avance quepa en esos 50 ms, las fotos siguen saliendo a su hora. Lo que se gasta es el **margen**, y el intervalo no lo ve.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

No hace falta: el 04 sigue con este repo.

## Resumen

| Pieza | Para qué |
|---|---|
| Skill | Un procedimiento ocasional que el agente carga solo cuando lo necesita |
| Carga progresiva | Nombre y descripción siempre; el cuerpo al activarse; los scripts al ejecutarlos |
| `name` | 1–64 caracteres, minúsculas, números y guiones; igual que la carpeta |
| `description` | Qué hace y cuándo usarla: lo único que el agente ve antes de cargarla |
| Script con código de salida | El trabajo repetible: mismo método cada vez y un pasa o falla |
| `/nombre-de-la-skill` | Invocarla a mano en Claude Code |
| `.agents/skills` | Donde la buscan Codex y OpenCode; un enlace evita duplicarla |
