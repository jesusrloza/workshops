// La cola de Bodega: decide qué tarea entra en la línea, la lanza y la deja esperando tu firma. No decide ningún modelo.
// Uso: bun scripts/cola.ts [--dry-run | firmar <ticket> | repetir <ticket>]
import { Database } from "bun:sqlite";
import { mkdirSync } from "node:fs";
import { resolve } from "node:path";

export const CUPO = 3;      // piezas en proceso: en la línea, detenidas o esperando tu firma
const TOPE_USD = "3";       // lo más que puede gastar la sesión que implementa

export type Tarea = { ticket: number; titulo: string; rama: string; archivos: string[]; criterios: string[]; espera: number[] };
export type Estado = "linea" | "detenida" | "firma" | "hecha";
export type Fila = {
  ticket: number; estado: Estado; paso: string; motivo: string; costo: number; rondas: number;
  verde: number | null; riesgo: string; inicio: number; fin: number | null; pid: number;
};

/** Qué entra ahora y por qué espera lo demás. Mismas entradas, misma respuesta. */
export function elegir(tareas: Tarea[], estados: Map<number, Estado>) {
  const ocupan = tareas.filter((t) => estados.has(t.ticket) && estados.get(t.ticket) !== "hecha");
  const dinero = (t: Tarea) => t.archivos.includes("src/multas.ts");
  const entran: Tarea[] = [];
  const esperan: { ticket: number; motivo: string }[] = [];
  for (const t of tareas) {
    if (estados.has(t.ticket)) continue;
    const motivo = (() => {
      const falta = t.espera.filter((n) => estados.get(n) !== "hecha");
      if (falta.length) return `va después de #${falta.join(", #")}`;
      for (const o of ocupan) {
        const choque = t.archivos.find((a) => o.archivos.includes(a));
        if (choque) return `${choque} lo tiene #${o.ticket}`;
      }
      if (ocupan.some(dinero)) return "hay una tarea que mueve dinero, y va sola";
      if (dinero(t) && ocupan.length) return "mueve dinero: entra cuando no haya nada más en proceso";
      if (ocupan.length >= CUPO) return `el cupo de ${CUPO} está lleno`;
    })();
    if (motivo) esperan.push({ ticket: t.ticket, motivo });
    else { entran.push(t); ocupan.push(t); }
  }
  return { entran, esperan };
}

/** Lo que haría fallar la cola a mitad de camino, dicho antes de empezar. */
export function errores(tareas: Tarea[]): string[] {
  const e: string[] = [];
  const nums = tareas.map((t) => t.ticket);
  if (new Set(nums).size < nums.length) e.push("hay un ticket repetido");
  if (new Set(tareas.map((t) => t.rama)).size < tareas.length) e.push("hay una rama repetida");
  for (const t of tareas) {
    if (!/^cola-[0-9]+-[a-z0-9-]+$/.test(t.rama)) e.push(`#${t.ticket}: rama no válida: ${t.rama}`);
    if (!t.archivos.length) e.push(`#${t.ticket}: sin archivos`);
    if (!t.criterios.length) e.push(`#${t.ticket}: sin criterios`);
    for (const n of t.espera) if (!nums.includes(n)) e.push(`#${t.ticket}: espera a #${n}, que no está en la cola`);
  }
  // Si se esperan en círculo, ninguna de esas tareas entraría nunca.
  const libres = new Set<number>();
  while (tareas.some((t) => !libres.has(t.ticket) && t.espera.every((n) => libres.has(n)) && libres.add(t.ticket)));
  if (!e.length && libres.size < nums.length) e.push(`se esperan en círculo: #${nums.filter((n) => !libres.has(n)).join(", #")}`);
  return e;
}

export const raiz = resolve(import.meta.dir, "..");

export async function sh(cmd: string[], cwd = raiz) {
  const p = Bun.spawn(cmd, { cwd, stdout: "pipe", stderr: "pipe", stdin: "ignore" });
  const [out, err, code] = await Promise.all([new Response(p.stdout).text(), new Response(p.stderr).text(), p.exited]);
  return { ok: code === 0, out: out.trim(), err: err.trim() };
}

/** La tabla vive en la carpeta git común: la ven todos los worktrees y ningún commit se la lleva. */
export async function abrirCola() {
  const db = new Database(resolve(raiz, (await sh(["git", "rev-parse", "--git-common-dir"])).out, "cola.db"), { create: true, strict: true });
  db.run("PRAGMA busy_timeout = 5000");
  db.run(`CREATE TABLE IF NOT EXISTS tareas (ticket INTEGER PRIMARY KEY, estado TEXT NOT NULL, paso TEXT NOT NULL DEFAULT '',
    motivo TEXT NOT NULL DEFAULT '', costo REAL NOT NULL DEFAULT 0, rondas INTEGER NOT NULL DEFAULT 0, verde INTEGER,
    riesgo TEXT NOT NULL DEFAULT '', inicio INTEGER NOT NULL, fin INTEGER, pid INTEGER NOT NULL)`);
  return db;
}

export const filas = (db: Database) => db.query("SELECT * FROM tareas").all() as Fila[];
export const estadosDe = (db: Database) => new Map(filas(db).map((f) => [f.ticket, f.estado]));

/** La cola firmada: la de main, no la que haya sin commit en la carpeta. */
export async function leerCola(): Promise<Tarea[]> {
  const r = await sh(["git", "show", "main:docs/cola.json"]);
  if (!r.ok) throw new Error("docs/cola.json no está en main: fírmala con un commit");
  return JSON.parse(r.out).tareas;
}

function anotar(db: Database, ticket: number, cambios: Partial<Fila>) {
  const campos = Object.keys(cambios);
  db.query(`UPDATE tareas SET ${campos.map((c) => `${c} = $${c}`).join(", ")} WHERE ticket = $ticket`).run({ ...cambios, ticket });
}

const carpeta = (t: Tarea) => resolve(raiz, "../cola", t.rama);

/** Una tarea por toda la línea: implementar, check, revisor, check otra vez y riesgo. Devuelve por qué se detuvo, o "". */
async function linea(db: Database, t: Tarea): Promise<string> {
  const dir = carpeta(t);
  const wt = await sh(["git", "worktree", "add", "-q", dir, "-b", t.rama, "main"]);
  if (!wt.ok) return wt.err;

  const pedido = `Resuelve el ticket #${t.ticket}: ${t.titulo} (datos/tickets.md). Estás en la rama ${t.rama}, en tu propio worktree; otras tareas corren a la vez en otras ramas.

Está hecho cuando:
${t.criterios.map((c) => `- ${c}`).join("\n")}

Toca solo estos archivos: ${t.archivos.join(", ")}. Si necesitas otro, no lo toques: para y explícalo en el PR. Haz el commit en esta rama, con la descripción del PR en docs/pr/${t.rama}.md: qué cambió, la salida real de bash scripts/check.sh y lo que no cubre.`;
  const a = await sh(["claude", "-p", pedido, "--permission-mode", "auto", "--max-budget-usd", TOPE_USD, "--output-format", "json"], dir);
  let costo = 0;
  try {
    const r = JSON.parse(a.out);
    costo = r.total_cost_usd ?? 0;
    anotar(db, t.ticket, { costo });
    if (r.is_error) return `la sesión terminó con error (${r.subtype})`;
  } catch { return `la sesión no dio resultado: ${a.err.slice(-200)}`; }

  const comprobar = async () => {
    anotar(db, t.ticket, { paso: "check" });
    const verde = (await sh(["bash", "scripts/check.sh"], dir)).ok;
    anotar(db, t.ticket, { verde: Number(verde) });
    if (!verde) return "check.sh en rojo";
    if ((await sh(["git", "status", "--porcelain", "--", ".", ":!docs/pr"], dir)).out) return "dejó cambios sin commit";
    const cambiados = (await sh(["git", "diff", "--name-only", `main...${t.rama}`])).out.split("\n").filter(Boolean);
    if (!cambiados.some((f) => !f.startsWith("docs/pr/"))) return "la rama no trae cambios";
    const fuera = cambiados.filter((f) => !t.archivos.includes(f) && !f.startsWith(`docs/pr/${t.rama}`));
    return fuera.length ? `se salió de su carril: ${fuera.join(", ")}` : "";
  };
  const antes = await comprobar();
  if (antes) return antes;

  anotar(db, t.ticket, { paso: "revisor" });
  const rev = await sh(["bash", "scripts/revisar.sh"], dir);
  for (const m of rev.out.matchAll(/([\d.]+) USD/g)) costo += Number(m[1]);
  anotar(db, t.ticket, { costo, rondas: (rev.out.match(/^ronda/gm) ?? []).length });
  await sh(["git", "add", "docs/pr"], dir);
  await sh(["git", "commit", "-qm", `Revisión de #${t.ticket}`], dir);
  if (!rev.ok) return rev.out.split("\n").at(-1)!;

  const despues = await comprobar();   // el autor pudo tocar el código en una ronda
  if (despues) return despues;
  anotar(db, t.ticket, { riesgo: (await sh(["bash", "scripts/riesgo.sh", "main", t.rama])).out.match(/riesgo: (\w+)/)?.[1] ?? "" });
  return "";
}

const vivo = (pid: number) => { try { process.kill(pid, 0); return true; } catch { return false; } };

async function correr(db: Database, tareas: Tarea[]) {
  for (const f of filas(db).filter((f) => f.estado === "linea")) {
    if (vivo(f.pid)) throw new Error("ya hay una cola en marcha");
    anotar(db, f.ticket, { estado: "detenida", motivo: "la cola se cortó", fin: Date.now() });
  }
  mkdirSync(resolve(raiz, "../cola"), { recursive: true });
  const enMarcha = new Set<Promise<void>>();
  while (true) {
    for (const t of elegir(tareas, estadosDe(db)).entran) {
      db.query("INSERT INTO tareas (ticket, estado, paso, inicio, pid) VALUES (?, 'linea', 'implementa', ?, ?)").run(t.ticket, Date.now(), process.pid);
      console.log(`#${t.ticket} entra en la línea (${t.rama})`);
      const p = linea(db, t).catch((e) => String(e)).then((motivo) => {
        anotar(db, t.ticket, { estado: motivo ? "detenida" : "firma", motivo, paso: "", fin: Date.now() });
        const f = filas(db).find((f) => f.ticket === t.ticket)!;
        console.log(`#${t.ticket} ${motivo ? `detenida: ${motivo}` : "espera tu firma"} · ${f.costo.toFixed(2)} USD · ${f.rondas} ronda(s)${f.riesgo && ` · riesgo ${f.riesgo}`}`);
      }).finally(() => enMarcha.delete(p));
      enMarcha.add(p);
    }
    if (!enMarcha.size) break;
    await Promise.race([...enMarcha, Bun.sleep(2000)]);   // cada 2 s mira también si firmaste algo
  }
  for (const e of elegir(tareas, estadosDe(db)).esperan) console.log(`#${e.ticket} espera: ${e.motivo}`);
}

/** Tu firma: main entra en la rama, el check corre ahí y solo en verde pasa a main. */
async function firmar(db: Database, t: Tarea) {
  if (estadosDe(db).get(t.ticket) !== "firma") throw new Error(`#${t.ticket} no está esperando tu firma`);
  if ((await sh(["git", "branch", "--show-current"])).out !== "main") throw new Error("ponte en main para firmar");
  const dir = carpeta(t);
  const parar = (motivo: string) => { anotar(db, t.ticket, { estado: "detenida", motivo }); return new Error(`#${t.ticket} detenida: ${motivo}; main no cambió`); };
  if (!(await sh(["git", "merge", "-q", "--no-edit", "main"], dir)).ok) { await sh(["git", "merge", "--abort"], dir); throw parar("choca con main"); }
  if (!(await sh(["bash", "scripts/check.sh"], dir)).ok) throw parar("en rojo al unirla con main");
  const m = await sh(["git", "merge", "-q", "--no-ff", t.rama, "-m", `Une ${t.rama} (#${t.ticket})`]);
  if (!m.ok) throw new Error(m.err);
  anotar(db, t.ticket, { estado: "hecha" });
  await sh(["git", "worktree", "remove", dir]);
  console.log(`#${t.ticket} en main, con el check en verde`);
}

/** Devuelve una tarea detenida a la cola. Su rama no se borra: queda con otro nombre. */
async function repetir(db: Database, t: Tarea) {
  if (estadosDe(db).get(t.ticket) !== "detenida") throw new Error(`#${t.ticket} no está detenida`);
  const dir = carpeta(t);
  if ((await sh(["git", "worktree", "list", "--porcelain"])).out.includes(`worktree ${dir}\n`)) {
    const w = await sh(["git", "worktree", "remove", dir]);
    if (!w.ok) throw new Error(`${dir} tiene cambios sin commit: guárdalos o quita el worktree tú`);
  }
  if ((await sh(["git", "rev-parse", "-q", "--verify", t.rama])).ok) {
    const r = await sh(["git", "branch", "-m", t.rama, `${t.rama}-intento-${Date.now()}`]);
    if (!r.ok) throw new Error(r.err);
  }
  db.query("DELETE FROM tareas WHERE ticket = ?").run(t.ticket);
  console.log(`#${t.ticket} vuelve a la cola`);
}

if (import.meta.main) {
  try {
    const [orden, num] = process.argv.slice(2);
    const tareas = await leerCola();
    const mal = errores(tareas);
    if (mal.length) throw new Error(mal.join("\n"));
    const db = await abrirCola();
    if (orden === "--dry-run") {
      const { entran, esperan } = elegir(tareas, estadosDe(db));
      for (const t of entran) console.log(`#${t.ticket} entra: ${t.archivos.join(", ")}`);
      for (const e of esperan) console.log(`#${e.ticket} espera: ${e.motivo}`);
      if (!entran.length && !esperan.length) console.log("no queda nada por lanzar");
    } else if (orden === "firmar" || orden === "repetir") {
      const t = tareas.find((t) => t.ticket === Number(num));
      if (!t) throw new Error(`#${num} no está en la cola`);
      await (orden === "firmar" ? firmar : repetir)(db, t);
    } else if (orden === undefined) await correr(db, tareas);
    else throw new Error("uso: bun scripts/cola.ts [--dry-run | firmar <ticket> | repetir <ticket>]");
  } catch (e) { console.error(`cola: ${(e as Error).message}`); process.exit(1); }
}
