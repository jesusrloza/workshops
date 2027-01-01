import { describe, expect, test } from "bun:test";
import { abrir, sembrar } from "../src/db";
import { MAX_ACTIVOS, devolver, herramientas, prestar } from "../src/bodega";

function nueva() {
  const db = abrir(":memory:");
  sembrar(db);
  return db;
}

describe("bodega", () => {
  test("prestar marca la herramienta y vence a los 7 días", () => {
    const db = nueva();
    const p = prestar(db, 1, 1, "2026-12-01");
    expect(p.vence).toBe("2026-12-08");
    expect(herramientas(db)[0].prestada).toBe(1);
  });

  test("una herramienta prestada no se presta otra vez", () => {
    const db = nueva();
    prestar(db, 1, 1, "2026-12-01");
    expect(() => prestar(db, 1, 2, "2026-12-01")).toThrow("ya está prestada");
  });

  test("nadie tiene más de MAX_ACTIVOS préstamos a la vez", () => {
    const db = nueva();
    for (let h = 1; h <= MAX_ACTIVOS; h++) prestar(db, h, 1, "2026-12-01");
    expect(() => prestar(db, MAX_ACTIVOS + 1, 1, "2026-12-01")).toThrow("máximo");
  });

  test("devolver a tiempo no genera multa", () => {
    const db = nueva();
    const p = prestar(db, 1, 1, "2026-12-01");
    expect(devolver(db, p.id, "2026-12-08")).toEqual({ multa: 0 });
  });

  test("devolver tarde genera multa de 10 por día", () => {
    const db = nueva();
    const p = prestar(db, 1, 1, "2026-12-01");
    expect(devolver(db, p.id, "2026-12-11")).toEqual({ multa: 30 });
  });
});
