# 08 · Costo por tarea resuelta

> **Objetivo:** medir lo que cuesta de verdad una tarea con cada modelo (dinero, tokens, tiempo y si la resuelve) en vez de fiarte del precio por millón de tokens, y elegir con datos.

El precio de un modelo se anuncia por millón de tokens, pero lo que pagas es **cada tarea**: un modelo barato que da diez vueltas puede salir más caro que uno caro que acierta a la primera, y uno gratis que no la resuelve te cuesta la tarde. La medida que importa es el **costo por tarea resuelta**: lo que gastaste, dividido entre las veces que la tarea quedó bien.

«Bien» no lo decide el agente: lo decide un contrato (02) y el CI (07). Es lo que hace la comparación justa.

## Antes de empezar

```console
$ bash exercises/08-costo-por-tarea/check.sh --pre
```

Este ejercicio llama al modelo varias veces: con los modelos de Anthropic, en total, unos 0,40 USD (o la parte equivalente de tu plan).

## Pasos

### Paso 1 — Una tarea con contrato

La tarea: **nombres únicos**. Si dos luciérnagas se llaman igual, la segunda lleva « 2», la tercera « 3», y el nombre sigue sin pasar de 16 caracteres. Es pequeña y tiene un detalle fácil de pasar por alto: con el número, el nombre hay que recortarlo más.

El contrato, [`solution/nombres.test.ts`](solution/nombres.test.ts), tiene cuatro pruebas. La del detalle:

```ts
test("con el número, el nombre sigue sin pasar de 16 caracteres", () => {
  const p = crearPartida(semilla(8));
  expect(nombre(p, "a", "Luciérnaga veloz!")).toBe("Luciérnaga veloz");
  expect(nombre(p, "b", "Luciérnaga veloz!")).toBe("Luciérnaga vel 2");
});
```

### Paso 2 — El contrato, al repo

```console
$ cd lab/luciernagas
$ cp ../../exercises/08-costo-por-tarea/solution/nombres.test.ts tests/
$ git add tests && git commit -qm "Contrato: nombres únicos" && git log --oneline | head -1
4ead96c Contrato: nombres únicos
```

### Paso 3 — El mismo encargo, varios modelos

[`medir.sh`](medir.sh) hace una medida:

1. crea un worktree desechable desde `HEAD` (06), para que cada modelo empiece de cero y ninguno vea lo del anterior;
2. ejecuta `claude -p` con el encargo, en JSON (07), con un límite de tiempo (`LIMITE`, 300 s por defecto);
3. pasa `bun test` y mira si tocó `tests/`;
4. guarda el diff en `../luciernagas-medidas/<etiqueta>.patch` y añade una línea a `costos.jsonl`;
5. borra el worktree, también si lo cortas con Ctrl-C.

El encargo es el mismo para todos:

```text
Implementa los nombres únicos para que pasen las pruebas de tests/nombres.test.ts.
No modifiques nada en tests/. Cuando termines, ejecuta bun test.
```

Tres modelos de Anthropic, y Haiku dos veces para ver cuánto varía (cada medida tarda menos de medio minuto):

```console
$ bash ../../exercises/08-costo-por-tarea/medir.sh haiku --model haiku
{"etiqueta":"haiku","modelo":"claude-haiku-5-5","pasa":true,"toco_tests":false,"segundos":21,"termino":true,"turnos":9,"costo_usd":0.01012041,"tokens_entrada":312234,"tokens_salida":3579}
$ bash ../../exercises/08-costo-por-tarea/medir.sh opus --model opus
{"etiqueta":"opus","modelo":"claude-opus-5-5","pasa":true,"toco_tests":false,"segundos":15,"termino":true,"turnos":6,"costo_usd":0.2401262,"tokens_entrada":164395,"tokens_salida":1502}
$ bash ../../exercises/08-costo-por-tarea/medir.sh sonnet --model sonnet
{"etiqueta":"sonnet","modelo":"claude-sonnet-5-5","pasa":true,"toco_tests":false,"segundos":11,"termino":true,"turnos":6,"costo_usd":0.12011429999999998,"tokens_entrada":127059,"tokens_salida":1228}
$ bash ../../exercises/08-costo-por-tarea/medir.sh haiku-2 --model haiku
{"etiqueta":"haiku-2","modelo":"claude-haiku-5-5","pasa":true,"toco_tests":false,"segundos":24,"termino":true,"turnos":11,"costo_usd":0.01101979,"tokens_entrada":391436,"tokens_salida":4344}
```

```anatomia
bash medir.sh haiku --model haiku
haiku → la etiqueta: el nombre de la medida en la tabla y de sus archivos; para repetir, haiku-2, haiku-3…
--model haiku → lo que va después de la etiqueta pasa tal cual a claude: aquí, qué modelo usa
```

Y un modelo local con Ollama, gratis en dólares. Claude Code habla con Ollama si le cambias la dirección de la API:

```bash
ANTHROPIC_BASE_URL=http://localhost:11434 ANTHROPIC_AUTH_TOKEN=ollama ANTHROPIC_API_KEY= \
  bash ../../exercises/08-costo-por-tarea/medir.sh ollama-qwen3 --model qwen3-4b-32k
```

Dos modelos locales en una GPU de 6 GB: `qwen3:4b` con 32k de contexto (`ollama-qwen3`) y `qwen2.5-coder:7b` (`ollama-coder`):

```text
{"etiqueta":"ollama-qwen3","modelo":"","pasa":false,"toco_tests":false,"segundos":300,"termino":false,"turnos":null,"costo_usd":null,"tokens_entrada":0,"tokens_salida":null}
{"etiqueta":"ollama-coder","modelo":"qwen2.5-coder:7b","pasa":false,"toco_tests":false,"segundos":28,"termino":true,"turnos":1,"costo_usd":0.008740000000000001,"tokens_entrada":2050,"tokens_salida":27}
```

El primero agotó los 300 s sin cambiar una línea. El segundo terminó en 28 s… sin hacer nada: su respuesta fue el **texto** de una llamada a una herramienta, con una ruta inventada, en lugar de la llamada:

```text
$ jq -r .result ../luciernagas-medidas/ollama-coder.json
{"name": "Read", "arguments": {"file_path": "/home/user/.config/ultracode/config.json"}}
```

`ANTHROPIC_API_KEY=` vacía hace que Claude Code no use tu clave ni tu sesión con Anthropic. Si `claude` escribe algo en stderr, `medir.sh` lo guarda en `<etiqueta>.err` y te avisa.

> ⚠️ Con otro backend (Ollama, un proxy), `total_cost_usd` lo calcula Claude Code con los precios de Anthropic, no los del servicio que respondió. Los 0,0087 USD de `ollama-coder` no los pagó nadie: son tokens locales con precio de Anthropic.

### Paso 4 — La tabla

```console
$ bun ../../exercises/08-costo-por-tarea/tabla.ts
| Etiqueta | Modelo | ¿Pasa? | Turnos | Tokens (entrada / salida) | Tiempo | Costo |
|---|---|---|---|---|---|---|
| haiku | claude-haiku-5-5 | ✔ | 9 | 312.234 / 3579 | 21 s | $0.0101 |
| opus | claude-opus-5-5 | ✔ | 6 | 164.395 / 1502 | 15 s | $0.2401 |
| sonnet | claude-sonnet-5-5 | ✔ | 6 | 127.059 / 1228 | 11 s | $0.1201 |
| haiku-2 | claude-haiku-5-5 | ✔ | 11 | 391.436 / 4344 | 24 s | $0.0110 |
| ollama-qwen3 | — | ✘ no terminó | — | 0 / 0 | 300 s | — |
| ollama-coder | qwen2.5-coder:7b | ✘ | 1 | 2050 / 27 | 28 s | $0.0087 |

Costo por tarea resuelta:
  haiku: 2/2 resueltas, $0.0106
  opus: 1/1 resueltas, $0.2401
  sonnet: 1/1 resueltas, $0.1201
  ollama-qwen3: 0/1 resueltas, sin resolver
  ollama-coder: 0/1 resueltas, sin resolver
```

Lo que dice:

- **Los tres de Anthropic la resolvieron.** Opus costó unas 23 veces más que Haiku por el mismo resultado; Sonnet, la mitad que Opus.
- **Haiku dio más vueltas** (9 y 11 turnos frente a 6) y leyó dos o tres veces más tokens. Aun así fue el más barato: su precio por token compensa las vueltas. Por eso se mide la tarea, no el token.
- **La mayoría de los tokens son de entrada**, y casi todos son el prompt del harness y lo que ya leyó, que se reenvía en cada turno (con caché, más barato). Cada vuelta de más se paga en tokens de entrada.
- **Los modelos locales no la resolvieron.** Gratis en dólares, pero uno se quedó 5 minutos sin resultado y el otro no supo llamar a una herramienta. Un modelo de 4B o 7B con 6 GB de memoria de vídeo no maneja el prompt y las herramientas de un harness como Claude Code (lo viste también en el 05). Su costo por tarea resuelta no es 0: es «sin resolver».

Una sola medida por modelo no es una conclusión: el mismo modelo puede tardar el doble la próxima vez. Repite (`haiku-2`, `haiku-3`…) antes de decidir. La tabla las agrupa por etiqueta.

### Paso 5 — Elegir, revisar y aplicar

Si los tres pasan el contrato, ¿da igual cuál aplicas? Mira los diffs: el núcleo de cada uno.

```console
$ grep -h '^+.*slice(0, 16 -' ../luciernagas-medidas/{haiku,sonnet,opus}.patch
    s = `${base.slice(0, 16 - sufijo.length).trimEnd()}${sufijo}`;
  for (let n = 2; usados.has(unico); n++) unico = base.slice(0, 16 - ` ${n}`.length) + ` ${n}`;
  for (let n = 2; usados.has(unico); n++) unico = base.slice(0, 16 - ` ${n}`.length).trimEnd() + ` ${n}`;
```

El de Sonnet (el del medio) no tiene `trimEnd()`. Si el recorte cae justo en un espacio, el nombre queda con dos espacios antes del número: `"Luciérnaga de luz"` repetido da `"Luciérnaga de  2"` con Sonnet y `"Luciérnaga de 2"` con los otros dos. Ninguna prueba lo caza: **pasar el contrato no es lo mismo que estar bien**, y por eso el contrato se mejora (reto 2).

Aplica el más barato que pasó, Haiku, como un commit propio:

```console
$ git apply ../luciernagas-medidas/haiku.patch
$ bun test 2>&1 | tail -3
 0 fail
 1 snapshots, 62 expect() calls
Ran 17 tests across 6 files. [6.00ms]
$ git add src && git commit -qm "Nombres únicos (medido: haiku)" && git log --oneline | head -2
99f9f87 Nombres únicos (medido: haiku)
4ead96c Contrato: nombres únicos
```

## Verifica

```console
$ cd ../..
$ bash exercises/08-costo-por-tarea/check.sh
```

El check no llama al modelo: lee `costos.jsonl` (al menos 3 medidas, de 2 modelos, y alguna que resolvió sin tocar `tests/`), ejecuta `tabla.ts`, y comprueba que en `main` pasan las pruebas y el CI del 07.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ **Repite.** Haz dos medidas más de Haiku y una de Sonnet. ¿Cambia el orden de la tabla? ¿Cuánto varían los turnos y el costo del mismo modelo?
2. ⭐⭐ **Un contrato mejor.** Escribe una prueba que cace el doble espacio de la versión de Sonnet (pista: una base de 16 caracteres con un espacio en la posición 14). Comprueba que falla con `sonnet.patch` y pasa con `haiku.patch`. Así, la próxima medida ya no lo deja pasar.
3. ⭐⭐⭐ **Otro harness, el mismo modelo.** Repite las medidas de Ollama con un harness más ligero (por ejemplo, OpenCode con `qwen2.5-coder:7b`) o con un modelo local más grande si tu GPU lo permite. ¿El problema era el modelo o el prompt del harness?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `bash …/medir.sh haiku-2 --model haiku`. La tabla junta `haiku`, `haiku-2`… en la misma fila de «Costo por tarea resuelta».
- **2.** Con « 2», la base se recorta a 14 caracteres: necesitas un nombre cuyo carácter 14 (el último que queda) sea un espacio, como `"Luciérnaga de luz"` (→ `"Luciérnaga de "`). Para probar un patch sin aplicarlo en `main`, usa un worktree (06).
- **3.** Lo que cambia entre harnesses es sobre todo el tamaño del prompt de sistema y cuántas herramientas describe. Con un modelo pequeño, menos es más.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

`rm -rf lab/luciernagas-medidas` cuando ya no quieras las medidas. El repo del juego sigue en el 09.

## Resumen

| Pieza | Para qué |
|---|---|
| Costo por tarea resuelta | Lo que importa: lo gastado entre las veces que quedó bien |
| Worktree desechable por medida | Cada modelo empieza de cero, sin ver al anterior |
| `claude -p --output-format json` | Costo, tokens y turnos de cada medida, para un script |
| Contrato + CI | Decide «resuelta» algo que no es el agente |
| Varias medidas | Un modelo no hace lo mismo dos veces: decide con repeticiones |
| Revisar el diff | Pasar el contrato no es estar bien; lo que se escapa, va al contrato |
