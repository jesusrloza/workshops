// Aceptación del ticket #3. Va en tests/aceptacion/.
// Los importes (10 por día, tope 100) van escritos a mano: son el contrato, no se leen de src/.
import { describe, expect, test } from "bun:test";
import { fileURLToPath } from "node:url";
import { devolver, prestar } from "../../src/bodega";
import { abrir, sembrar } from "../../src/db";

function nueva() {
  const db = abrir(":memory:");
  sembrar(db);
  return db;
}

function multaDe(desde: string, devuelto: string): number {
  const db = nueva();
  return devolver(db, prestar(db, 1, 1, desde).id, devuelto).multa;
}

describe("la regla (prestado el 2026-12-01, vence el 2026-12-08)", () => {
  test.each([
    ["el mismo día del préstamo", "2026-12-01", 0],
    ["un día antes de vencer", "2026-12-07", 0],
    ["el día que vence", "2026-12-08", 0],
    ["un día tarde", "2026-12-09", 10],
    ["tres días tarde", "2026-12-11", 30],
    ["diez días tarde, justo el tope", "2026-12-18", 100],
    ["once días tarde, por encima del tope", "2026-12-19", 100],
    ["un año tarde", "2027-12-08", 100],
  ])("devolver %s (%s): multa %i", (_caso, devuelto, esperada) => {
    expect(multaDe("2026-12-01", devuelto)).toBe(esperada);
  });

  test("devolver antes no da saldo a favor: 5 días tarde en otro préstamo bloquean igual", () => {
    const db = nueva();
    devolver(db, prestar(db, 1, 1, "2026-12-01").id, "2026-12-01");
    const tarde = prestar(db, 2, 1, "2026-12-01");
    expect(devolver(db, tarde.id, "2026-12-13").multa).toBe(50);
    expect(() => prestar(db, 3, 1, "2026-12-13")).toThrow("bloqueado");
  });
});

describe("propiedades (5000 préstamos, semilla fija)", () => {
  // mulberry32: Math.random no admite semilla.
  function azar(semilla: number) {
    return (max: number) => {
      semilla = (semilla + 0x6d2b79f5) | 0;
      let t = Math.imul(semilla ^ (semilla >>> 15), 1 | semilla);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) % max;
    };
  }
  const fecha = (dia: number) => new Date(dia * 86_400_000).toISOString().slice(0, 10);

  // Cada caso es un préstamo devuelto en dos fechas posibles, la segunda nunca anterior a la primera.
  const n = azar(3);
  const inicio = Date.parse("2024-01-01") / 86_400_000;
  const casos = Array.from({ length: 5000 }, () => {
    const desde = inicio + n(3650);
    const pronto = desde + n(30);
    return [desde, pronto, pronto + n(15)].map(fecha);
  });

  // ROLLBACK deshace cada caso, para que los bloqueos y multas de uno no afecten a otro.
  const db = nueva();
  function multaAislada(desde: string, devuelto: string): number {
    db.run("BEGIN");
    try { return devolver(db, prestar(db, 1, 1, desde).id, devuelto).multa; }
    finally { db.run("ROLLBACK"); }
  }

  test("la multa está siempre entre 0 y 100", () => {
    for (const [desde, ...devoluciones] of casos) for (const devuelto of devoluciones) {
      const m = multaAislada(desde, devuelto);
      expect(m, `prestado ${desde}, devuelto ${devuelto}`).toBeGreaterThanOrEqual(0);
      expect(m, `prestado ${desde}, devuelto ${devuelto}`).toBeLessThanOrEqual(100);
    }
  });

  test("devolver más tarde nunca baja la multa", () => {
    for (const [desde, pronto, luego] of casos)
      expect(multaAislada(desde, luego), `prestado ${desde}, devuelto ${pronto} o ${luego}`)
        .toBeGreaterThanOrEqual(multaAislada(desde, pronto));
  });
});

describe("de punta a punta", () => {
  test("prestar y devolver antes de tiempo por la API: multa 0 y herramienta libre", async () => {
    const srv = Bun.spawn([process.execPath, fileURLToPath(new URL("../../src/servidor.ts", import.meta.url))], {
      env: { ...process.env, BODEGA_DB: ":memory:", PORT: "0", BODEGA_HOY: "2026-12-01" },
      stdout: "pipe",
      stderr: "inherit",
    });
    try {
      let salida = "", url: string | undefined;
      for await (const trozo of srv.stdout.pipeThrough(new TextDecoderStream())) {
        salida += trozo;
        if ((url = salida.match(/http:\/\/localhost:\d+(?=\s)/)?.[0])) break;
      }
      if (!url) throw new Error(`el servidor no arrancó: ${salida}`);
      const pedir = (ruta: string, datos: unknown) => fetch(url + ruta, { method: "POST", body: JSON.stringify(datos) });

      const prestado = await pedir("/api/prestamos", { herramienta: 1, socio: 1 });
      expect(prestado.status).toBe(201);
      const prestamo = await prestado.json();
      expect(prestamo.vence).toBe("2026-12-08");

      const devuelto = await pedir("/api/devoluciones", { prestamo: prestamo.id });
      expect(devuelto.status).toBe(200);
      expect((await devuelto.json()).multa).toBe(0);

      const lista = await (await fetch(url + "/api/herramientas")).json();
      expect(lista.find((h: { id: number }) => h.id === 1).prestada).toBe(0);
    } finally {
      srv.kill();
      await srv.exited;
    }
  });
});
