# Soluciones · 01

El final del ejercicio: [`AGENTS.md`](AGENTS.md) y [`CLAUDE.md`](CLAUDE.md) (una línea: `@AGENTS.md`) en la raíz de `lab/luciernagas`, en un commit.

**1.** Si el agente terminó sin ejecutar `bun test`, refuerza la orden en «Verificar» («Antes de dar una tarea por terminada, ejecuta…») o, mejor, haz que no dependa de su memoria: un hook que ejecute las pruebas al terminar (ejercicio 04). La prueba que se pide:

```ts
test("una luciérnaga parada no se mueve", () => {
  const p = crearPartida(semilla(6));
  const j = unir(p, "a", "Ana");
  p.luces = [];
  const { x, y } = j;
  avanzar(p, 1);
  expect([j.x, j.y]).toEqual([x, y]);
});
```

**2.** En `unir`, el color sale de `p.jugadores.size % COLORES.length`. Con tres jugadores (colores 0, 1 y 2), si sale el segundo quedan dos; el siguiente que entra recibe el color 2, que ya tiene el tercero. Una corrección: elegir el primer color que nadie usa (y repetir solo si hay más jugadores que colores). Lo que se busca en el reto es el **método**: con solo el síntoma, el agente debería escribir primero una prueba que falla (entran tres, sale uno, entra otro: cuatro colores distintos entre tres jugadores) y después arreglar `unir`. Si arregla sin prueba, añade a «Reglas»: «todo fallo se reproduce primero con una prueba que falla».

**3.** OpenCode y Codex CLI leen `AGENTS.md` sin más. Con un modelo local pequeño, la respuesta suele ser la correcta si la pregunta es tan directa como la del paso 2: el archivo hace el trabajo que el modelo pequeño no haría solo explorando el repo.
