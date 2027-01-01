# Soluciones · 08

El final del ejercicio: `tests/nombres.test.ts` en su commit de contrato, la implementación medida en otro commit (una referencia en [`src/motor.ts`](src/motor.ts), función `nombreLibre`), y `lab/luciernagas-medidas/` con al menos tres medidas de dos modelos.

**1.** Con dos medidas de Haiku, los turnos fueron 9 y 11, los tokens de entrada 312 234 y 391 436, y el costo 0,0101 y 0,0110 USD: un 10 % de diferencia en dinero, un 25 % en tokens. Con tan poca diferencia entre modelos baratos, una sola medida puede cambiar el orden; entre Haiku y Opus (más de 20 veces) no.

**2.** La prueba:

```ts
test("al recortar para el número no quedan dos espacios", () => {
  const p = crearPartida(semilla(9));
  nombre(p, "a", "Luciérnaga de luz");
  expect(nombre(p, "b", "Luciérnaga de luz")).toBe("Luciérnaga de 2");
});
```

Para probar cada patch sin tocar `main`, un worktree desechable desde el commit del contrato:

```bash
git worktree add -q --detach ../prueba-patch HEAD~1
cd ../prueba-patch && git apply ../luciernagas-medidas/sonnet.patch && bun test tests/nombres.test.ts
cd ../luciernagas && git worktree remove --force ../prueba-patch
```

Con `sonnet.patch` sale `"Luciérnaga de  2"` y falla; con `haiku.patch` pasa. La prueba va en un commit propio, como todo cambio del contrato (07).

**3.** Lo que se ve en las medidas: `qwen2.5-coder:7b` contestó con el texto de una llamada a herramienta (`{"name": "Read", …}`) en lugar de hacerla, y `qwen3:4b` no terminó en 5 minutos. Con Claude Code, el prompt de sistema y la descripción de todas sus herramientas son decenas de miles de tokens antes de tu encargo; un modelo pequeño se pierde ahí. Un harness con menos herramientas y un prompt más corto le da más opciones, y un modelo más grande también, pero en una GPU de 6 GB no cabe mucho más. La conclusión práctica: para un modelo local, tareas pequeñas y un harness ligero; para tareas con herramientas, un modelo remoto barato suele salir más a cuenta que la tarde perdida.
