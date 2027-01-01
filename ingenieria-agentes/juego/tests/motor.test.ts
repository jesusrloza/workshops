import { describe, expect, test } from "bun:test";
import { ALTO, ANCHO, LUCES, RADIO, VELOCIDAD, avanzar, crearPartida, dirigir, salir, semilla, unir } from "../src/motor";

describe("motor", () => {
  test("una partida nueva tiene sus luces dentro del prado", () => {
    const p = crearPartida(semilla(1));
    expect(p.luces).toHaveLength(LUCES);
    for (const l of p.luces) {
      expect(l.x).toBeGreaterThanOrEqual(RADIO);
      expect(l.y).toBeLessThanOrEqual(ALTO - RADIO);
    }
  });

  test("unir y salir", () => {
    const p = crearPartida(semilla(2));
    const j = unir(p, "a", "  Ana  ");
    expect(j.nombre).toBe("Ana");
    expect(unir(p, "b", "").nombre).toBe("anónima");
    salir(p, "a");
    expect([...p.jugadores.keys()]).toEqual(["b"]);
  });

  test("en diagonal no se va más rápido", () => {
    const p = crearPartida(semilla(3));
    unir(p, "a", "Ana");
    dirigir(p, "a", { x: 5, y: -7 });
    const { dir } = p.jugadores.get("a")!;
    expect(Math.hypot(dir.x, dir.y)).toBeCloseTo(1);
  });

  test("avanzar mueve a VELOCIDAD y no sale del prado", () => {
    const p = crearPartida(semilla(4));
    const j = unir(p, "a", "Ana");
    j.x = 100; j.y = 100;
    p.luces = []; // sin luces cerca que recoger
    dirigir(p, "a", { x: 1, y: 0 });
    avanzar(p, 0.5);
    expect(j.x).toBeCloseTo(100 + VELOCIDAD * 0.5);
    avanzar(p, 60);
    expect(j.x).toBe(ANCHO - RADIO);
  });

  test("recoger una luz suma un punto y se repone", () => {
    const p = crearPartida(semilla(5));
    const j = unir(p, "a", "Ana");
    p.luces[0] = { id: 999, x: j.x, y: j.y };
    avanzar(p, 0);
    expect(j.puntos).toBe(1);
    expect(p.luces).toHaveLength(LUCES);
    expect(p.luces.some((l) => l.id === 999)).toBe(false);
  });
});
