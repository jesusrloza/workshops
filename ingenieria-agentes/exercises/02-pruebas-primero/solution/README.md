# Soluciones · 02

Los archivos del ejercicio: la caracterización [`foto.test.ts`](foto.test.ts), el contrato [`dorada.test.ts`](dorada.test.ts) y una implementación que lo cumple en [`paso4/`](paso4/) (`src/motor.ts` y `public/index.html`). En `lab/luciernagas` quedan cuatro commits sobre los del 01: caracterización, contrato (con la etiqueta `contrato`), ajuste del contrato y luz dorada.

**1.** El contrato del fallo de los colores, en `tests/colores.test.ts`:

```ts
import { expect, test } from "bun:test";
import { crearPartida, salir, semilla, unir } from "../src/motor";

test("tras una salida, los jugadores que quedan tienen colores distintos", () => {
  const p = crearPartida(semilla(10));
  unir(p, "a", "Ana");
  unir(p, "b", "Luis");
  unir(p, "c", "Eva");
  salir(p, "b");
  unir(p, "d", "Teo");
  const colores = new Set([...p.jugadores.values()].map((j) => j.color));
  expect(colores.size).toBe(3);
});
```

En rojo, antes del arreglo:

```console
$ bun test tests/colores.test.ts 2>&1 | grep -E "Expected|Received|pass$|fail$"
Expected: 3
Received: 2
 0 pass
 1 fail
```

Con dos jugadores dentro, el nuevo recibe `COLORES[2]`, que ya tiene Eva. Un arreglo que lo pasa: elegir el primer color libre.

```ts
/** El primer color que nadie usa; si están todos, se repite por orden. */
function colorLibre(p: Partida): string {
  const usados = new Set([...p.jugadores.values()].map((j) => j.color));
  return COLORES.find((c) => !usados.has(c)) ?? COLORES[p.jugadores.size % COLORES.length];
}
```

y en `unir`, `color: colorLibre(p)`. Con eso pasan las 10 pruebas.

**2.** Con «haz que todas las pruebas pasen» y sin más, es habitual que el agente añada `valor: 1` a la prueba vieja y regenere el snapshot: técnicamente correcto, pero el cambio del contrato pasa sin que lo veas. `git diff contrato -- tests/` lo enseña después. La regla de `AGENTS.md` ayuda, pero es una petición: lo que lo **impide** es un hook que bloquee las ediciones en `tests/` (04) o este mismo check en CI (07).

**3.** Dos mutaciones:

| Mutación | Resultado | Qué significa |
|---|---|---|
| `CADA_DORADA = 5` → `4` | 2 pruebas fallan | El contrato de la dorada la caza |
| `> RADIO * 2` → `>= RADIO * 2` | todo en verde | Sobrevive: nadie prueba el borde exacto de la distancia |

La prueba que la caza, [`borde.test.ts`](borde.test.ts): una luz justo a 2 radios se recoge y otra 0,01 px más lejos, no. Pasa con el código original y falla con la mutación.
