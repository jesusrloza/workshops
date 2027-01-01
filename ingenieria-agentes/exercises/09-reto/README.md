# 09 · Reto final

> **Objetivo:** una función nueva de punta a punta con todo lo del taller: el agente propone un plan, tú decides, escribes el contrato, el agente implementa en su worktree, revisas el diff, el CI dice que sí y el cambio llega a `main`. Tú escribes pocas líneas de código, y todas son pruebas.

La función: **un límite de mensajes**. Hoy, un cliente puede mandar miles de mensajes por segundo y el servidor los procesa todos. Con el límite, cada conexión puede mandar como mucho 20 por segundo, y lo que sobra se ignora.

Este ejercicio te guía menos que los anteriores: los pasos dicen qué hacer y enseñan una ejecución real, pero lo que proponga tu agente será distinto. Lo importante son las decisiones.

## Antes de empezar

```console
$ bash exercises/09-reto/check.sh --pre
```

El agente trabaja dos veces (plan e implementación): con Sonnet, unos 0,30 USD en total.

## Pasos

### Paso 1 — El plan, del agente

Antes de escribir nada, pídele un plan. En **modo plan**, el agente lee el repo pero no puede cambiar nada:

```console
$ cd lab/luciernagas
$ claude -p "Quiero limitar los mensajes de cada jugador en el servidor: como mucho 20 por segundo; lo que sobra se ignora. Haz un plan breve (menos de 30 líneas): qué archivos y funciones, qué pruebas escribirías y qué riesgos ves. No escribas código." --permission-mode plan --model sonnet --output-format json > ../luciernagas-plan.json
$ jq '{is_error, num_turns, total_cost_usd}' ../luciernagas-plan.json
{
  "is_error": false,
  "num_turns": 4,
  "total_cost_usd": 0.1311486
}
$ mkdir -p docs/planes && jq -r .result ../luciernagas-plan.json > docs/planes/limitador.md
```

```anatomia
claude -p "…" --permission-mode plan --model sonnet
--permission-mode plan → el agente puede leer y pensar, pero no editar ni ejecutar nada que cambie el repo
--model sonnet → para un plan corto, el modelo del medio del 08: barato y suficiente
```

Lee el plan entero en `docs/planes/limitador.md`. El que salió aquí se titula «Plan: límite de 20 mensajes/s por jugador» y empieza así:

```text
**Contexto.** El servidor procesa cada mensaje del WebSocket sin límite. Un cliente puede inundarlo. La regla es del juego, así que va en `src/motor.ts` con su prueba. El reloj se queda fuera del motor (AGENTS.md).

**Archivos y funciones**
- `src/motor.ts`: nueva constante `MAX_MENSAJES = 20` y una función pura `admitir(marcas: number[], ahora: number): boolean`.
  - Ventana deslizante de 1000 ms. Descarta de `marcas` lo anterior a `ahora - 1000`.
```

Y sigue con el servidor, cinco pruebas y los riesgos. El mejor hallazgo está en los riesgos: el cliente manda un mensaje en cada `keydown` y `keyup`, y si el límite descarta un `keyup`, el jugador se queda moviéndose para siempre. Eso no lo habrías visto sin leer el cliente.

### Paso 2 — Tus decisiones

Un plan del agente es una propuesta. Tu trabajo es aceptar lo bueno, cambiar lo que no te convence y dejarlo escrito. Aquí:

- **El sitio.** El agente lo puso en `motor.ts` porque `AGENTS.md` dice que «toda regla nueva del juego» va ahí. Siguió la letra de la regla, pero esto no es una regla del juego: protege al servidor. Es lo que avisa [el artículo de Anthropic de diciembre de 2026](https://claude.dev/blog/rethinking-claude-code-best-practices/): los modelos actuales aplican una regla más allá de lo que querías, y el porqué de la regla les dice dónde acaba. Va en un módulo propio, y en `AGENTS.md` se añade una regla para este caso, también con su porqué.
- **El algoritmo.** Propone una ventana deslizante (una lista de hasta 20 marcas de tiempo). Una **cubeta de fichas** hace lo mismo con dos números: se recupera a 20 fichas por segundo, con un tope de 20, y cada mensaje gasta una.
- **Lo que se acepta:** el estado en la conexión (`ws.data`), que desaparece al cerrarla y no hay que limpiar; `performance.now()`; el límite antes del `JSON.parse`; y dos de sus pruebas («los rechazados no cuentan» y «un ritmo de 20/s pasa entero»), que van al contrato.
- **El riesgo del `keyup`:** aceptado por ahora (una persona no llega a 20 teclas por segundo). Es el reto 1.

Están en [`solution/decisiones.md`](solution/decisiones.md). Añádelas al plan, aclara la regla y súbelo todo:

```console
$ cat ../../exercises/09-reto/solution/decisiones.md >> docs/planes/limitador.md
$ sed -i '/^- Toda regla nueva del juego/a - Lo que protege al servidor (límites, validar lo que llega) va en su propio módulo de `src/`, puro y con su prueba, porque no es una regla del juego y así también se prueba sin arrancar el servidor.' AGENTS.md
$ git add docs AGENTS.md && git commit -qm "Plan: limitador de mensajes"
```

El plan queda en el repo: quien llegue después (una persona o un agente) sabe qué se decidió y por qué.

### Paso 3 — El contrato

[`solution/limitador.test.ts`](solution/limitador.test.ts): cinco pruebas, con el tiempo como parámetro para no tener que esperar. La que viene del plan del agente:

```ts
test("los rechazados no cuentan: quien sigue insistiendo no queda bloqueado para siempre", () => {
  const c = crearCubeta(20, 0);
  for (let i = 0; i < 1000; i++) permitir(c, 0);
  expect(permitir(c, 100)).toBe(true); // en 100 ms se recuperan 2
});
```

```console
$ cp ../../exercises/09-reto/solution/limitador.test.ts tests/
$ bun test 2>&1 | grep -oE "Cannot find module '[^']+'|^ [0-9]+ (pass|fail)$"
Cannot find module '../src/limitador'
 17 pass
 1 fail
$ git add tests && git commit -qm "Contrato: limitador de mensajes" && git log --oneline | head -2
292ab84 Contrato: limitador de mensajes
7f8ff2c Plan: limitador de mensajes
```

### Paso 4 — El agente implementa, en su worktree

Un worktree para la rama (06), y el encargo, que apunta al plan y al contrato en vez de repetirlos:

```console
$ git worktree add -q ../luciernagas-limitador -b limitador && cd ../luciernagas-limitador
$ claude -p "Implementa el plan de docs/planes/limitador.md, con sus decisiones, para que pase tests/limitador.test.ts. No modifiques nada en tests/. Al terminar, ejecuta bash scripts/ci.sh." --model sonnet --permission-mode acceptEdits --allowedTools "Bash(bun test*)" "Bash(bash scripts/ci.sh)" --output-format json > ../luciernagas-implementa.json
$ jq '{is_error, num_turns, duration_ms, total_cost_usd}' ../luciernagas-implementa.json
{
  "is_error": false,
  "num_turns": 12,
  "duration_ms": 19248,
  "total_cost_usd": 0.14931550000000002
}
```

`--allowedTools` le deja ejecutar las pruebas y el CI, nada más. Su resumen (`jq -r .result`) termina con esto:

```text
No hice dos pasos de verificación del plan: la skill `partida-de-prueba` y el script manual de 100 mensajes seguidos. El segundo es el único que prueba el límite contra un servidor real, porque `ci.sh` solo cubre la cubeta aislada.
```

Un buen informe dice qué **no** comprobó. Lo harás tú en el paso 7.

### Paso 5 — Revisar el diff

```console
$ git status --short
 M AGENTS.md
 M src/servidor.ts
?? src/limitador.ts
```

Lee los dos archivos de `src/` ([`solution/src/`](solution/src/) tiene lo que escribió aquí). `limitador.ts` son 14 líneas: la cubeta y `permitir`. En `servidor.ts`, la cubeta se crea en el `upgrade` y se comprueba en la primera línea de `message`.

¿Y `AGENTS.md`? El agente añadió por su cuenta una línea: «El límite de mensajes está en `src/limitador.ts`…». Repite lo que dice el código, y `AGENTS.md` tiene que ser corto (01). Fuera:

```console
$ git restore AGENTS.md
$ git add src && git commit -qm "Limitador de mensajes: 20 por segundo y conexión" && git log --oneline | head -3
bfc07b5 Limitador de mensajes: 20 por segundo y conexión
292ab84 Contrato: limitador de mensajes
7f8ff2c Plan: limitador de mensajes
$ bash scripts/ci.sh
▶ pruebas
 0 fail
 1 snapshots, 148 expect() calls
Ran 22 tests across 7 files. [14.00ms]
▶ compila
▶ ningún commit cambia tests/ y el código a la vez
✔ todo en orden
```

### Paso 6 — A main, y recoger

```console
$ cd ../luciernagas
$ git merge --no-ff --no-edit limitador
Merge made by the 'ort' strategy.
 src/limitador.ts | 14 ++++++++++++++
 src/servidor.ts  |  7 +++++--
 2 files changed, 19 insertions(+), 2 deletions(-)
 create mode 100644 src/limitador.ts
$ bash scripts/ci.sh 2>&1 | tail -2
▶ ningún commit cambia tests/ y el código a la vez
✔ todo en orden
$ git worktree remove ../luciernagas-limitador && git branch -d limitador
Deleted branch limitador (was bfc07b5).
$ git log --oneline --graph | head -6
*   c9e8655 Merge branch 'limitador'
|\  
| * bfc07b5 Limitador de mensajes: 20 por segundo y conexión
|/  
* 292ab84 Contrato: limitador de mensajes
* 7f8ff2c Plan: limitador de mensajes
```

`--no-ff` crea el commit de merge aunque pudiera avanzar sin él: en la historia queda que el limitador llegó como una unidad, desde su rama.

### Paso 7 — Contra el servidor de verdad

Las pruebas comprueban la cubeta sola; falta ver que el servidor la usa bien. [`inundar.ts`](inundar.ts) manda 20 mensajes «quieta» y, de golpe, 5 «a la derecha». Si el límite funciona, esos 5 se ignoran y la luciérnaga no se mueve:

```console
$ PUERTO=4399 bun src/servidor.ts >/dev/null &
$ sleep 1
$ bun ../../exercises/09-reto/inundar.ts
x al empezar: 39.5 · x medio segundo después: 39.5 → quieta: los 5 se ignoraron
$ kill %1
```

Con el servidor de antes del merge (`git show HEAD~1:src/servidor.ts`), la misma prueba dice `se movió: el límite no actuó` y sale con 1: la prueba distingue los dos casos.

## Verifica

```console
$ cd ../..
$ bash exercises/09-reto/check.sh
```

El check repasa el método entero: el plan con tus decisiones, en un commit anterior al contrato; el contrato solo con pruebas y sin cambios desde entonces; ningún commit posterior que mezcle pruebas y código (con el `ci.sh` del 07); el merge; y `inundar.ts` contra el servidor arrancado.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐⭐ **El `keyup` perdido.** Haz que no importe: el cliente reenvía su dirección cada 100 ms aunque no cambie (10 mensajes por segundo, por debajo del límite). Plan, contrato (¿qué se puede probar sin navegador?), worktree, CI y merge, como en este ejercicio.
2. ⭐⭐ **Otra función, otro modelo.** Elige una función tuya (un marcador de la ronda anterior, luces que se apagan…) y repite el ciclo entero con Haiku en vez de Sonnet. Mide con `--output-format json` lo que cuesta cada paso. ¿Dónde se nota el modelo: en el plan o en la implementación?
3. ⭐⭐⭐ **Que el agente haga el ciclo.** Escribe una skill (03) `funcion-nueva` que guíe al agente por los pasos de este ejercicio y se detenga en los dos sitios donde decides tú: tras el plan y tras el contrato. ¿Qué tiene que hacer el hook del 04 para que no pueda saltarse el segundo?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** En el cliente, un `setInterval(() => ws.readyState === 1 && ws.send(JSON.stringify(dir())), 100)`. Lo que se puede probar sin navegador está del lado del servidor: que 10 mensajes por segundo durante un minuto pasan todos (una prueba más en el contrato del limitador, en su propio commit).
- **2.** Suma `total_cost_usd` de cada `claude -p`. En el 08, Haiku dio más vueltas que Sonnet para la misma tarea; en un plan, una vuelta de más se nota menos que una idea de menos.
- **3.** La skill puede terminar cada fase con «para y pide confirmación». Lo que la hace cumplir no es la skill: es el hook que bloquea `tests/` y el CI que rechaza mezclar pruebas y código.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

`rm -f lab/luciernagas-plan.json lab/luciernagas-implementa.json`. Para borrar todo lo del taller y empezar de cero: `bash scripts/cleanup.sh`.

## Resumen

| Pieza | Quién | Para qué |
|---|---|---|
| Plan (`--permission-mode plan`) | Agente | Leer el repo y proponer, sin tocar nada |
| Decisiones, en el plan | Tú | Lo que se acepta, lo que cambia y por qué, en el repo |
| Contrato | Tú | Cuándo está terminado, antes de empezar |
| Implementación, en un worktree | Agente | Código y CI en verde, en su rama |
| Revisión del diff | Tú | Lo que se sale del encargo, aunque pase todo |
| CI y merge | La máquina, y tú | Que nada mezcle pruebas y código; la historia, legible |
| Prueba contra el servidor | Tú | Lo que el agente dijo que no comprobó |
