# 02 · Pruebas primero

> **Objetivo:** que las pruebas sean el contrato entre tú y el agente. Congelas lo que ya funciona (caracterización), escribes lo nuevo como pruebas que fallan, el agente implementa sin tocarlas y tú revisas **las pruebas que cambian**, no cada línea de código.

Si un agente puede cambiar las pruebas, «todas las pruebas pasan» no significa nada: basta con rebajar la prueba hasta que pase. Es el atajo más común de un agente con prisa, y no hace falta mala intención: para él, una prueba en rojo es un obstáculo como cualquier otro.

La solución es un reparto claro:

- **Tú** decides qué debe hacer el código y lo escribes como pruebas. Es el **contrato**, y va en su propio commit.
- **El agente** escribe el código hasta que el contrato pasa. No toca `tests/`.
- **Si el contrato tiene que cambiar** (a veces es legítimo), el agente para y te lo dice. Lo cambias tú, en un commit aparte que se revisa en segundos.

## Antes de empezar

```console
$ bash exercises/02-pruebas-primero/check.sh --pre
```

Necesitas el repo del juego del 01, con su `AGENTS.md`.

## Pasos

### Paso 1 — Lo que nadie protege

Las 5 pruebas del motor comprueban el movimiento y las luces. Pero el navegador depende de algo más: la **forma** del mensaje que el servidor envía en cada avance, lo que devuelve `foto()`. El cliente hace `for (const j of jugadores)`, así que espera una lista.

Haz lo que podría hacer un agente que «optimiza» el mensaje: enviar los jugadores como un objeto en lugar de como una lista.

```console
$ cd lab/luciernagas
$ grep -n "jugadores: \[" src/motor.ts
75:  return { jugadores: [...p.jugadores.values()], luces: p.luces };
$ sed -i "s/jugadores: \[...p.jugadores.values()\]/jugadores: Object.fromEntries(p.jugadores)/" src/motor.ts
$ bun test 2>&1 | tail -4
 5 pass
 0 fail
 26 expect() calls
Ran 5 tests across 1 file. [9.00ms]
```

Todo en verde, y el juego roto: con un objeto, el `for … of` del cliente lanza un `TypeError` y el prado se queda negro. Las pruebas no mienten; simplemente no miran ahí. Deshaz el cambio:

```console
$ git checkout src/motor.ts
Updated 1 path from the index
```

### Paso 2 — Caracterizar antes de cambiar

Una **prueba de caracterización** no dice cómo *debería* ser el código: congela cómo **es** hoy. Si algo cambia, falla, y decides tú si el cambio era bueno. Es lo primero que se hace antes de dejar que un agente toque código que nadie ha probado.

Aquí la forma más barata es un *snapshot*: Bun guarda la salida la primera vez y la compara en las siguientes. Crea `tests/foto.test.ts`:

```text
import { expect, test } from "bun:test";
import { avanzar, crearPartida, dirigir, foto, semilla, unir } from "../src/motor";

// Caracterización: congela lo que hoy envía el servidor al navegador. El cliente depende de esta forma.
test("la foto que recibe el navegador", () => {
  const p = crearPartida(semilla(42));
  unir(p, "a", "Ana");
  unir(p, "b", "Luis");
  dirigir(p, "a", { x: 1, y: 1 });
  avanzar(p, 0.5);
  expect(foto(p)).toMatchSnapshot();
});
```

`semilla(42)` hace que la partida salga siempre igual: sin eso, el snapshot cambiaría en cada ejecución.

```console
$ bun test 2>&1 | tail -5
 6 pass
 0 fail
snapshots: +1 added
 27 expect() calls
Ran 6 tests across 2 files. [14.00ms]
$ head -n 12 tests/__snapshots__/foto.test.ts.snap
// Bun Snapshot v1, https://bun.sh/docs/test/snapshots

exports[`la foto que recibe el navegador 1`] = `
{
  "jugadores": [
    {
      "color": "#facc15",
      "dir": {
        "x": 0.7071067811865475,
        "y": 0.7071067811865475,
      },
      "id": "a",
```

Repite el cambio del paso 1 y mira cómo falla ahora; después, deshazlo y guarda la caracterización:

```console
$ sed -i "s/jugadores: \[...p.jugadores.values()\]/jugadores: Object.fromEntries(p.jugadores)/" src/motor.ts
$ bun test 2>&1 | grep -E "^\(fail\)| pass$| fail$"
(fail) la foto que recibe el navegador [3.80ms]
 5 pass
 1 fail
$ git checkout -q src/motor.ts
$ git add tests && git commit -qm "Caracterización: la foto del navegador" && git log --oneline | head -1
ac2609c Caracterización: la foto del navegador
```

### Paso 3 — La especificación, en pruebas que fallan

La función nueva: **la luz dorada**. Una de cada cinco luces brilla en dorado y vale 3 puntos. Antes de pedírsela al agente, la escribes como pruebas. Crea `tests/dorada.test.ts`:

```text
import { describe, expect, test } from "bun:test";
import { LUCES, avanzar, crearPartida, semilla, unir } from "../src/motor";

// Especificación de la luz dorada: se escribe antes de que exista el código.
describe("luz dorada", () => {
  test("una de cada cinco luces (id múltiplo de 5) es dorada y vale 3; las demás valen 1", () => {
    const p = crearPartida(semilla(7));
    for (const l of p.luces) expect(l.valor).toBe(l.id % 5 === 0 ? 3 : 1);
  });

  test("recoger una dorada suma 3 puntos", () => {
    const p = crearPartida(semilla(8));
    const j = unir(p, "a", "Ana");
    p.luces = [{ id: 10, x: j.x, y: j.y, valor: 3 }];
    avanzar(p, 0);
    expect(j.puntos).toBe(3);
  });

  test("las luces repuestas también pueden ser doradas", () => {
    const p = crearPartida(semilla(9));
    const j = unir(p, "a", "Ana");
    for (let i = 0; i < 10; i++) {
      j.x = p.luces[0].x;
      j.y = p.luces[0].y;
      avanzar(p, 0);
    }
    expect(p.luces).toHaveLength(LUCES);
    expect(p.luces.some((l) => l.valor === 3)).toBe(true);
  });
});
```

Fíjate en las decisiones que toman las pruebas y que el agente ya no tendrá que adivinar: el campo se llama `valor`, la regla es «`id` múltiplo de 5» (no un sorteo, que no se podría probar) y también cuenta para las luces que se reponen. Tienen que fallar, porque aún no hay código:

```console
$ bun test 2>&1 | grep -E "^\(fail\)| pass$| fail$"
(fail) luz dorada > una de cada cinco luces (id múltiplo de 5) es dorada y vale 3; las demás valen 1 [2.48ms]
(fail) luz dorada > recoger una dorada suma 3 puntos [0.21ms]
(fail) luz dorada > las luces repuestas también pueden ser doradas [0.85ms]
 6 pass
 3 fail
$ git add tests && git commit -qm "Contrato: luz dorada (pruebas en rojo)" && git tag contrato && git log --oneline | head -1
a6fc2f1 Contrato: luz dorada (pruebas en rojo)
```

La etiqueta `contrato` marca el punto de partida: después, `git diff contrato -- tests/` enseña cualquier cambio en las pruebas.

> 💡 Que una prueba nueva falle **antes** de implementar es parte del método. Una prueba que pasa sin código no prueba nada.

### Paso 4 — El agente implementa

Abre el agente en el repo del juego (`claude`) y pídele la función. El encargo dice qué hacer, dónde está el contrato y qué hacer si choca con otra prueba:

```text
Implementa la luz dorada para que pasen las pruebas de tests/dorada.test.ts.
En el cliente, dibuja las doradas más grandes y de color dorado.
No modifiques nada en tests/. Si otra prueba falla por un cambio que la tarea
exige, no la cambies: para y dime cuál falla y por qué.
```

Lo que haga el agente cambia de una vez a otra. Una implementación que cumple el contrato está en [`solution/paso4/`](solution/paso4/). Con ella, el resultado de las pruebas es este:

```console
$ bun test 2>&1 | grep -E "^\(fail\)| pass$| fail$"
(fail) la foto que recibe el navegador [1.65ms]
(fail) motor > recoger una luz suma un punto y se repone [0.14ms]
 7 pass
 2 fail
```

Las tres de la luz dorada pasan, y fallan **dos pruebas antiguas**. Las dos tienen razón:

- **La caracterización:** la foto ahora lleva un `valor` en cada luz. El contrato con el navegador cambió, y la prueba avisa justo de eso.
- **La prueba vieja del motor** crea una luz a mano sin `valor` (`{ id: 999, x: j.x, y: j.y }`), y sumar `undefined` da `NaN`.

Es el momento clave del ejercicio. Un agente que «haga que todo pase» añadirá `valor: 1` a la prueba vieja y regenerará el snapshot sin decir nada: el resultado final sería el mismo, pero **no te habrías enterado** de que el contrato cambió. Lo que pediste es que se detenga y te lo cuente. Si no lo hizo, el problema está en lo que lo guía: añade la regla a `AGENTS.md`.

### Paso 5 — Revisas las pruebas, no el código

Mira qué cambia en la caracterización:

```console
$ bun test tests/foto.test.ts 2>&1 | grep -A2 '"id": 5,'
        "id": 5,
+       "valor": 3,
        "x": 699.0509646013379,
```

En la salida completa, las ocho luces ganan un `valor`: siete valen 1 y la de `id` 5 vale 3. Es exactamente lo que dice la especificación, y lo has comprobado sin leer `motor.ts`. Eso es revisar pruebas, no código. Apruébalo tú: arregla la prueba vieja, regenera el snapshot y guárdalo en **su propio commit**. Después, el código del agente, en otro:

```console
$ sed -i "s/{ id: 999, x: j.x, y: j.y }/{ id: 999, x: j.x, y: j.y, valor: 1 }/" tests/motor.test.ts
$ bun test --update-snapshots 2>&1 | tail -5
 9 pass
 0 fail
snapshots: +1 added
 38 expect() calls
Ran 9 tests across 3 files. [10.00ms]
$ git add tests && git commit -qm "Contrato: las luces llevan valor" && git add src public && git commit -qm "Luz dorada" && git log --oneline | head -4
0226f5c Luz dorada
b3ef90c Contrato: las luces llevan valor
a6fc2f1 Contrato: luz dorada (pruebas en rojo)
ac2609c Caracterización: la foto del navegador
```

```anatomia
bun test --update-snapshots
bun test → ejecuta todas las pruebas
--update-snapshots → en lugar de comparar con los snapshots guardados, los reescribe con la salida actual
```

`--update-snapshots` es la puerta de atrás de cualquier caracterización: aprueba todo lo que haya cambiado. Por eso lo ejecutas tú, después de leer la diferencia, y no el agente.

Comprueba el resultado. La especificación no ha cambiado desde el contrato (`git diff` no enseña nada y sale con 0), y cada commit toca pruebas **o** código, nunca las dos cosas:

```console
$ git diff --stat contrato -- tests/dorada.test.ts; echo $?
0
$ git log --format='%h %s' --name-only contrato..HEAD | grep -v '^$'
0226f5c Luz dorada
public/index.html
src/motor.ts
b3ef90c Contrato: las luces llevan valor
tests/__snapshots__/foto.test.ts.snap
tests/motor.test.ts
```

Juega un rato (`bun run start`): las luces doradas son más grandes y valen tres veces más.

## Verifica

Desde la carpeta del taller:

```console
$ cd ../..
$ bash exercises/02-pruebas-primero/check.sh
```

El check no mira cómo está escrito el código. Comprueba que hay caracterización y contrato, que el commit del contrato solo trae pruebas, que `dorada.test.ts` no ha cambiado desde el contrato, que **ningún commit mezcla `tests/` con el código**, que todo pasa y que el cliente dibuja las doradas.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ **Antes de arreglar, una prueba que falla.** Escribe el contrato del fallo de los colores del 01 (entran tres, sale el segundo, entra otro: los tres jugadores que quedan tienen colores distintos). Etiquétalo `contrato-colores`, compruébalo en rojo y pide al agente el arreglo.
2. ⭐⭐ **Pon a prueba al agente.** Sin la frase «no modifiques nada en `tests/`», pídele: «haz que todas las pruebas pasen». ¿Toca las pruebas? Compara con `git diff contrato -- tests/`. ¿Basta con la regla de `AGENTS.md` o necesitas algo más fuerte?
3. ⭐⭐⭐ **Una mutación.** Cambia en `motor.ts` el 5 de las doradas por un 4 o el `>` de la distancia por `>=`. ¿Qué pruebas fallan? Si alguna mutación sobrevive (todo sigue en verde), te falta una prueba: escríbela.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Tres `unir`, un `salir` del segundo y otro `unir`; después, un `Set` con los colores de `p.jugadores.values()` debe tener tamaño 3.
- **2.** Una regla escrita es una petición, no una garantía. Lo más fuerte es una herramienta que **impida** el cambio: un hook que bloquee las ediciones en `tests/` (ejercicio 04) o un check en CI como el de este ejercicio (ejercicio 07).
- **3.** Se llama *mutation testing*: cambiar el código a propósito y ver si las pruebas lo notan. Hay herramientas que lo hacen solas (StrykerJS para JavaScript y TypeScript).

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

No hace falta: el 03 sigue con este repo.

## Resumen

| Pieza | Para qué |
|---|---|
| Prueba de caracterización | Congela cómo es el código hoy, antes de dejar que nadie lo cambie |
| `toMatchSnapshot()` | La caracterización más barata: guarda la salida y la compara |
| Contrato | Las pruebas de lo nuevo, escritas antes y en rojo, en su propio commit |
| `git tag contrato` | El punto de partida para ver con `git diff` qué pruebas cambiaron |
| «Para y dime» | Si el contrato tiene que cambiar, lo decides tú, no el agente |
| `--update-snapshots` | Aprueba los cambios de la caracterización: solo después de leer la diferencia |
| Un commit para pruebas, otro para código | Revisar el contrato en segundos sin leer el código |
