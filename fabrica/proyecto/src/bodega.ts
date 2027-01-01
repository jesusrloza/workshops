import type { Database } from "bun:sqlite";
import { BLOQUEO, multa } from "./multas";

export const DIAS_PRESTAMO = 7;
export const MAX_ACTIVOS = 2;

export type Herramienta = { id: number; nombre: string; categoria: string; prestada: number };
export type Prestamo = { id: number; herramienta: number; socio: number; desde: string; vence: string; devuelto: string | null };

export class ErrorBodega extends Error {}

function sumar(fecha: string, dias: number): string {
  return new Date(Date.parse(fecha) + dias * 86_400_000).toISOString().slice(0, 10);
}

export function herramientas(db: Database): Herramienta[] {
  return db.query(`SELECT h.id, h.nombre, h.categoria,
      EXISTS (SELECT 1 FROM prestamos p WHERE p.herramienta = h.id AND p.devuelto IS NULL) AS prestada
    FROM herramientas h ORDER BY h.id`).all() as Herramienta[];
}

export function prestar(db: Database, herramienta: number, socio: number, hoy: string): Prestamo {
  const s = db.query("SELECT bloqueado FROM socios WHERE id = ?").get(socio) as { bloqueado: number } | null;
  if (!s) throw new ErrorBodega("socio desconocido");
  if (s.bloqueado) throw new ErrorBodega("socio bloqueado por multas");
  if (!db.query("SELECT 1 FROM herramientas WHERE id = ?").get(herramienta)) throw new ErrorBodega("herramienta desconocida");
  if (db.query("SELECT 1 FROM prestamos WHERE herramienta = ? AND devuelto IS NULL").get(herramienta))
    throw new ErrorBodega("la herramienta ya está prestada");
  const activos = db.query("SELECT count(*) AS n FROM prestamos WHERE socio = ? AND devuelto IS NULL").get(socio) as { n: number };
  if (activos.n >= MAX_ACTIVOS) throw new ErrorBodega(`máximo ${MAX_ACTIVOS} préstamos a la vez`);
  return db.query("INSERT INTO prestamos (herramienta, socio, desde, vence) VALUES (?, ?, ?, ?) RETURNING *")
    .get(herramienta, socio, hoy, sumar(hoy, DIAS_PRESTAMO)) as Prestamo;
}

export function devolver(db: Database, prestamo: number, hoy: string): { multa: number } {
  const p = db.query("SELECT * FROM prestamos WHERE id = ?").get(prestamo) as Prestamo | null;
  if (!p) throw new ErrorBodega("préstamo desconocido");
  if (p.devuelto) throw new ErrorBodega("ya estaba devuelto");
  db.query("UPDATE prestamos SET devuelto = ? WHERE id = ?").run(hoy, prestamo);
  const m = multa(p.vence, hoy);
  if (m !== 0) {
    db.query("INSERT INTO multas (socio, prestamo, monto) VALUES (?, ?, ?)").run(p.socio, prestamo, m);
    const deuda = db.query("SELECT sum(monto) AS d FROM multas WHERE socio = ? AND pagada = 0").get(p.socio) as { d: number };
    if (deuda.d >= BLOQUEO) db.query("UPDATE socios SET bloqueado = 1 WHERE id = ?").run(p.socio);
  }
  return { multa: m };
}
