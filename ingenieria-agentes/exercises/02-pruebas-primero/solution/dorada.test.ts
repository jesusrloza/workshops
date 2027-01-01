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
