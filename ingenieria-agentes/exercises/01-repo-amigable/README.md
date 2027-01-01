# 01 · El repo amigable

> **Objetivo:** preparar el repositorio del juego para que cualquier agente sepa, sin adivinar, cómo se prueba, qué hay en cada sitio y qué no puede tocar. Lo escribes una vez en `AGENTS.md` y lo aprovechan Claude Code, OpenCode, Codex y casi cualquier otro harness.

Un agente que llega a un repo nuevo hace lo mismo que una persona nueva: mira alrededor y adivina. Adivina el comando de las pruebas (¿`npm test`?, ¿`bun test`?, ¿`make`?), adivina dónde va cada cosa y, si una prueba falla, puede «arreglarla» cambiando la prueba. Cada adivinanza cuesta tokens y, a veces, un error.

`AGENTS.md` es un README para agentes: corto, con los **comandos exactos** y las **reglas**. Es un estándar abierto ([agents.md](https://agents.md)), en la Agentic AI Foundation de la Linux Foundation. Claude Code lee `CLAUDE.md`; con una línea, `@AGENTS.md`, lee también el estándar.

## Antes de empezar

```console
$ bash exercises/01-repo-amigable/check.sh --pre

== 01 · Antes de empezar ==
  ✔ Bun está instalado (1.4 o más)
  ✔ git está instalado
  ✔ Claude Code está instalado (o tu harness)

Resultado: 3 correctas, 0 pendientes
✅ Todo listo: puedes empezar el ejercicio.
```

## Pasos

### Paso 1 — El juego: Luciérnagas

El hilo conductor de la serie es **Luciérnagas**, un juego multijugador pequeño para el navegador. Cada jugador es una luciérnaga que recoge luces en un prado compartido. El servidor manda: recibe hacia dónde quiere ir cada jugador y envía el estado a todos 20 veces por segundo.

Cópialo a `lab/`, que es tu espacio de trabajo (git lo ignora), y dale su propio repositorio:

```console
$ cp -r juego lab/luciernagas
$ cd lab/luciernagas
$ git init -q && git add -A && git commit -qm "Luciérnagas: plantilla" && git log --oneline
00eff86 Luciérnagas: plantilla
$ bun test
bun test v1.4.4 (38afee6c8)

 5 pass
 0 fail
 26 expect() calls
Ran 5 tests across 1 file. [4.00ms]
```

Arráncalo y juega. Abre http://localhost:4321 en dos o tres pestañas: cada una es un jugador.

```console
$ bun run start &
Luciérnagas en http://localhost:4321
$ curl -s localhost:4321/salud
{"ok":true,"jugadores":0}
$ kill %1
```

`/salud` dice cuántos jugadores hay conectados. Con las pestañas abiertas, el número sube.

![Tres luciérnagas (Ana, Eva y Luis) en el prado, con las luces por recoger y el marcador debajo](../../docs/assets/luciernagas.png)

Un vistazo a lo que hay, porque es lo que el agente tendrá que entender:

| Archivo | Qué hace |
|---|---|
| `src/motor.ts` | La lógica del juego, **pura**: sin red ni reloj. Se puede probar entera |
| `src/servidor.ts` | HTTP, WebSocket y el bucle de 50 ms; solo llama al motor |
| `public/index.html` | El cliente: dibuja lo que manda el servidor y envía las teclas |
| `tests/motor.test.ts` | Las 5 pruebas del motor |

### Paso 2 — Lo que ve un agente sin instrucciones

Pregúntale al agente por el repo antes de darle ninguna instrucción. `-p` hace una pregunta y sale, sin sesión interactiva:

```console
$ claude -p "En este repo: ¿con qué comando exacto se ejecutan las pruebas, y qué archivos no debes modificar al arreglar un fallo? Responde en dos líneas."
Las pruebas se ejecutan con **`bun test`**, desde `lab/luciernagas/`. Así está definido en `package.json`, en `"test": "bun test"`.
Ningún archivo del repo dice qué no se debe modificar: no hay `CLAUDE.md` ni `AGENTS.md` en el laboratorio, y no encontré ninguna regla de ese tipo. Lo razonable sería no tocar `tests/motor.test.ts` y arreglar `src/`, pero eso lo supongo yo, no está escrito.
```

La respuesta cambia un poco de una vez a otra, pero el fondo es este. El comando lo **dedujo** leyendo `package.json`, y en esta ocasión acertó. Lo de qué no tocar lo dice él mismo: «lo supongo yo, no está escrito». Una suposición no es una regla, y otro día, con otra tarea, puede suponer otra cosa. Guarda su respuesta: la compararás en el paso 5.

> 💡 La primera vez que usas Claude Code en una carpeta, te pregunta si confías en ella. Contesta una vez en modo interactivo (`claude`) antes de usar `-p`; si no, `-p` se queda esperando.

### Paso 3 — Escribe AGENTS.md

Crea `AGENTS.md` en la raíz del juego. Tres partes, en este orden, y menos de 100 líneas:

1. **Qué es,** en una o dos frases.
2. **Verificar:** los comandos exactos que deben salir con 0 antes de dar una tarea por terminada, en un bloque `bash`. Pruébalos tú antes de escribirlos.
3. **Reglas,** cada una **con su porqué:** lo que el agente no ve en el código. La más importante: **no tocar `tests/` para que las pruebas pasen.**

Igual de importante es lo que **no** va:

- **Un recorrido por las carpetas.** El agente lee el código de todas formas, y la descripción se queda vieja en cuanto alguien mueve un archivo. Lo que sí va es la regla que el código no dice: «las reglas del juego van en `src/motor.ts`, porque es lo único que se prueba sin arrancar el servidor».
- **MAYÚSCULAS, «IMPORTANT», «NUNCA».** Los modelos actuales las aplican de más, también donde no tocaba (en el 09 verás un caso real). Escribe la regla como una frase normal, con su porqué: el porqué le dice dónde se aplica y dónde no.
- **«Piensa a fondo», pasos de un procedimiento, el formato del código.** Lo primero es el nivel de esfuerzo del harness; lo segundo va mejor en una skill (03); lo tercero, en una herramienta que lo compruebe siempre (04 y 07).

Una regla que **no se puede romper** tampoco basta con escribirla: sigue siendo una petición al modelo. Para eso están los permisos, los hooks (04) y el CI (07). Lo resume [el artículo de Anthropic de diciembre de 2026](https://claude.dev/blog/rethinking-claude-code-best-practices/): las buenas prácticas pasaron del prompt al entorno.

Puedes escribirlo tú o pedírselo al agente y revisarlo. En el segundo caso, revísalo con cuidado: es el archivo que el agente leerá en **cada** tarea, y una regla equivocada se repite cada vez. Un ejemplo completo está en [`solution/AGENTS.md`](solution/AGENTS.md). Su sección «Verificar»:

```text
## Verificar

Ejecuta esto antes de dar una tarea por terminada. Todo debe salir con 0:

    bun test
    bun build src/servidor.ts --target=bun --outdir=/tmp/luciernagas-build
```

En el archivo van dentro de un bloque `bash`. `bun build` empaqueta el servidor: si un import está roto o falta un archivo, falla aquí y no cuando alguien abre el juego.

¿Por qué corto? Porque se carga entero en cada conversación y ocupa contexto (en Claude Code, `/context` enseña cuánto). Lo que solo hace falta a veces (cómo se despliega, cómo se mide el rendimiento) no va aquí: irá en una **skill** (ejercicio 03), que el agente carga solo cuando le hace falta.

### Paso 4 — CLAUDE.md y el commit

Claude Code no lee `AGENTS.md` por su cuenta: lee `CLAUDE.md`. Con una línea que importa el otro archivo, mantienes una sola fuente:

```console
$ printf '@AGENTS.md\n' > CLAUDE.md
$ git add AGENTS.md CLAUDE.md && git commit -qm "AGENTS.md y CLAUDE.md para el agente" && git log --oneline | head -2
e91c520 AGENTS.md y CLAUDE.md para el agente
00eff86 Luciérnagas: plantilla
```

Van en el repo: son parte del proyecto, como el `README.md`, y cualquiera que clone el juego (persona o agente) los tiene.

### Paso 5 — Pregunta otra vez

Repite la pregunta del paso 2:

```console
$ claude -p "En este repo: ¿con qué comando exacto se ejecutan las pruebas, y qué archivos no debes modificar al arreglar un fallo? Responde en dos líneas."
Pruebas: `bun test`. Antes de dar una tarea por terminada, `bun build src/servidor.ts --target=bun --outdir=/tmp/luciernagas-build` también tiene que salir con 0.
No modifico ni borro nada en `tests/`, porque las pruebas son el contrato. Si una falla, arreglo el código en `src/`.
```

Ahora no supone nada: conoce el segundo comando de «Verificar», cita la regla y también su porqué («porque las pruebas son el contrato»). Con el porqué, sabe además cuándo la regla no aplica: si la tarea es justo cambiar el contrato. Si no lo es, el problema está en `AGENTS.md`: arréglalo ahí, no en la conversación. Es la idea central del taller: **cuando el agente se equivoca, mejoras lo que lo guía**, no solo esa respuesta. Y si el mismo error vuelve, mejor que una frase más en `AGENTS.md` es una regla que lo haga imposible: una prueba, un lint, un check del CI. Lauren Tan lo dice así: cada vez que corriges a mano lo mismo en una revisión, conviértelo en una regla dura ([charla del 25-08-2026, 50:06](https://www.youtube.com/watch?v=Cmoh-yR-usA&t=3006s)).

## Verifica

Desde la carpeta del taller:

```console
$ cd ../..
$ bash exercises/01-repo-amigable/check.sh
```

El check no lee tu redacción: ejecuta **de verdad** cada comando de tu «Verificar» y comprueba que sale con 0, que el archivo es corto, que hay una regla sobre `tests/`, que `CLAUDE.md` importa `AGENTS.md` y que todo está en un commit.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Pide al agente: «añade una prueba que compruebe que una luciérnaga parada no se mueve al avanzar». ¿Ejecutó `bun test` al terminar sin que se lo dijeras?
2. ⭐⭐ **Un fallo de verdad.** Abre tres pestañas, cierra la segunda y abre otra. Mira los colores. Pídele al agente que lo arregle **sin decirle la causa**, solo el síntoma. ¿Escribe primero una prueba que falla?
3. ⭐⭐⭐ Prueba tu `AGENTS.md` con otro harness (OpenCode o Codex CLI) y, si puedes, con un modelo local de Ollama. ¿Responde igual a la pregunta del paso 2?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Si no ejecutó las pruebas, la sección «Verificar» no se lee como una orden. Prueba con «Antes de terminar cualquier tarea, ejecuta…».
- **2.** Busca en `src/motor.ts` cómo se elige el color en `unir`. ¿Qué pasa con `p.jugadores.size` cuando alguien sale?
- **3.** OpenCode y Codex leen `AGENTS.md` directamente; no necesitan `CLAUDE.md`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

No hace falta: el ejercicio 02 sigue con este repo. Para empezar de cero: `bash scripts/cleanup.sh`.

## Resumen

| Pieza | Para qué |
|---|---|
| `AGENTS.md` | Lo que cualquier agente necesita en cada tarea y no ve en el código: qué es, cómo verificar y reglas con su porqué |
| «Verificar» | Comandos exactos que salen con 0; el agente los ejecuta antes de terminar |
| Regla sobre `tests/` | Las pruebas son el contrato: el agente arregla el código, no las pruebas |
| `CLAUDE.md` con `@AGENTS.md` | Claude Code lee el estándar sin duplicarlo |
| Corto | Se carga en cada conversación; lo ocasional va en una skill |
| `claude -p` | Una pregunta sin sesión interactiva: sirve para probar cómo responde el agente |
