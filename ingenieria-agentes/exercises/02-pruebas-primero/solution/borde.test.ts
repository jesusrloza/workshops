import { expect, test } from "bun:test";
import { RADIO, avanzar, crearPartida, semilla, unir } from "../src/motor";

test("una luz justo a 2 radios se recoge; un poco más lejos, no", () => {
  const p = crearPartida(semilla(11));
  const j = unir(p, "a", "Ana");
  j.x = 100; j.y = 100;
  p.luces = [{ id: 1, x: 100 + RADIO * 2, y: 100, valor: 1 }, { id: 2, x: 100, y: 100 + RADIO * 2 + 0.01, valor: 1 }];
  avanzar(p, 0);
  expect(j.puntos).toBe(1);
  expect(p.luces.some((l) => l.id === 2)).toBe(true);
});
