import { Database } from "bun:sqlite";

/** Abre la base (":memory:" en las pruebas) y crea las tablas si no existen. */
export function abrir(ruta = "bodega.db"): Database {
  const db = new Database(ruta, { create: true, strict: true });
  db.run("PRAGMA foreign_keys = ON");
  db.run(`CREATE TABLE IF NOT EXISTS herramientas (
    id INTEGER PRIMARY KEY, nombre TEXT NOT NULL, categoria TEXT NOT NULL)`);
  db.run(`CREATE TABLE IF NOT EXISTS socios (
    id INTEGER PRIMARY KEY, nombre TEXT NOT NULL, bloqueado INTEGER NOT NULL DEFAULT 0)`);
  db.run(`CREATE TABLE IF NOT EXISTS prestamos (
    id INTEGER PRIMARY KEY,
    herramienta INTEGER NOT NULL REFERENCES herramientas(id),
    socio INTEGER NOT NULL REFERENCES socios(id),
    desde TEXT NOT NULL, vence TEXT NOT NULL, devuelto TEXT)`);
  db.run(`CREATE TABLE IF NOT EXISTS multas (
    id INTEGER PRIMARY KEY, socio INTEGER NOT NULL REFERENCES socios(id),
    prestamo INTEGER NOT NULL REFERENCES prestamos(id), monto INTEGER NOT NULL, pagada INTEGER NOT NULL DEFAULT 0)`);
  return db;
}

/** Datos de ejemplo: 8 herramientas y 3 socios. */
export function sembrar(db: Database): void {
  if (db.query("SELECT count(*) AS n FROM herramientas").get<{ n: number }>()!.n > 0) return;
  const h = db.prepare("INSERT INTO herramientas (nombre, categoria) VALUES (?, ?)");
  for (const [n, c] of [
    ["Taladro percutor", "eléctrica"], ["Escalera de 3 m", "altura"], ["Sierra circular", "eléctrica"],
    ["Juego de llaves", "mano"], ["Lijadora orbital", "eléctrica"], ["Carretilla", "jardín"],
    ["Pistola de silicón", "mano"], ["Desbrozadora", "jardín"],
  ]) h.run(n, c);
  const s = db.prepare("INSERT INTO socios (nombre) VALUES (?)");
  for (const n of ["Ana", "Luis", "Bea"]) s.run(n);
}
