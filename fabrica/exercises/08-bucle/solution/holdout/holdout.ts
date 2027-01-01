// Corre los escenarios ocultos contra uno o varios commits de Bodega y anota el resultado en resultados.jsonl.
// Uso: bun holdout.ts [commit…]   (sin nada: main). Sale con 1 si en el último falla alguno.
import { appendFileSync, mkdtempSync, rmSync } from "node:fs";
import { Database } from "bun:sqlite";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { escenarios, type Opciones } from "./escenarios";

const repo = resolve(process.env.BODEGA ?? join(import.meta.dir, "../bodega"));
const git = (...a: string[]) => {
  const r = Bun.spawnSync(["git", "-C", repo, ...a]);
  if (!r.success) throw new Error(r.stderr.toString().trim());
  return r.stdout.toString().trim();
};
// El reloj falso se carga antes que el servidor: Bodega no sabe que la están probando.
const RELOJ = `const R = Date, a = process.env.RELOJ; if (a) globalThis.Date = class extends R { constructor(...x) { super(...(x.length ? x : [a])); } static now() { return R.parse(a); } };`;

/** Una bodega de verdad con su base propia. `reabrir` cambia el día y conserva la base y el puerto. */
async function arrancar(codigo: string, dir: string, o: Opciones, puerto = "0", cerrar: (() => unknown)[] = []) {
  const { BODEGA_HOY: _, ...limpio } = process.env;
  const base = join(dir, "bodega.db");
  const srv = Bun.spawn(["bun", "--preload", join(dir, "reloj.ts"), "src/servidor.ts"], {
    cwd: codigo, stdout: "pipe", stderr: "ignore",
    env: { ...limpio, BODEGA_DB: base, PORT: puerto, ...(o.hoy && { BODEGA_HOY: o.hoy }), ...(o.reloj && { RELOJ: o.reloj }) },
  });
  cerrar.push(() => { srv.kill(); return srv.exited; });
  let salida = "";
  for await (const t of srv.stdout) { salida += new TextDecoder().decode(t); if (/localhost:\d+/.test(salida)) break; }
  const n = salida.match(/localhost:(\d+)/)?.[1];
  if (!n) throw new Error("el servidor no arrancó");
  if (o.sql) { const db = new Database(base); db.run(o.sql); db.close(); }
  const url = `http://localhost:${n}`;
  return {
    post: async (ruta: string, cuerpo: object) => {
      const r = await fetch(url + ruta, { method: "POST", body: JSON.stringify(cuerpo) });
      return { estado: r.status, datos: await r.json().catch(() => null) as any };
    },
    get: async (ruta: string) => (await fetch(url + ruta)).json() as Promise<any>,
    reabrir: async (nuevo: Opciones) => { srv.kill(); await srv.exited; return arrancar(codigo, dir, nuevo, n, cerrar); },
    pagina: async (ruta: string, { oscuro = false } = {}) => {
      const v = new Bun.WebView({ headless: true, backend: "chrome", width: 400, height: 800 });
      cerrar.push(() => v.close());
      if (oscuro) await v.navigate("about:blank");   // cdp necesita una página abierta
      if (oscuro) await v.cdp("Emulation.setEmulatedMedia", { features: [{ name: "prefers-color-scheme", value: "dark" }] });
      await v.navigate(url + ruta);
      return {
        js: (codigo: string) => v.evaluate(codigo),
        ir: (r: string) => v.navigate(url + r),
        hasta: async (js: string) => {
          for (let i = 0; i < 100; i++) { if (await v.evaluate(`Boolean(${js})`)) return; await Bun.sleep(50); }
          throw new Error(`en la página nunca pasó: ${js}`);
        },
      };
    },
  };
}
export type Bodega = Awaited<ReturnType<typeof arrancar>>;

async function probar(codigo: string, e: (typeof escenarios)[number]) {
  const dir = mkdtempSync(join(tmpdir(), "holdout-")), cerrar: (() => unknown)[] = [];
  await Bun.write(join(dir, "reloj.ts"), RELOJ);
  try {
    await Promise.race([e.correr((o = {}) => arrancar(codigo, dir, o, "0", cerrar)), Bun.sleep(30_000).then(() => { throw new Error("tardó más de 30 s"); })]);
    return { id: e.id, nombre: e.nombre, pasa: true, vio: "" };
  } catch (x) { return { id: e.id, nombre: e.nombre, pasa: false, vio: (x as Error).message }; }
  finally { for (const c of cerrar.reverse()) await c(); rmSync(dir, { recursive: true, force: true }); }
}

if (import.meta.main) {
  let ultimo = 0;
  for (const ref of process.argv.length > 2 ? process.argv.slice(2) : ["main"]) {
    const commit = git("rev-parse", "--short", `${ref}^{commit}`), codigo = mkdtempSync(join(tmpdir(), "bodega-"));
    try {
      // Una copia del commit, no la carpeta de trabajo: se mide lo que está en git.
      const tar = Bun.spawnSync(["git", "-C", repo, "archive", commit]).stdout;
      Bun.spawnSync(["tar", "-x", "-C", codigo], { stdin: tar });
      const r: Awaited<ReturnType<typeof probar>>[] = [];
      for (let i = 0; i < escenarios.length; i += 4) r.push(...await Promise.all(escenarios.slice(i, i + 4).map((e) => probar(codigo, e))));
      const bien = r.filter((x) => x.pasa).length;
      ultimo = r.length - bien;
      console.log(`${commit} ${git("log", "-1", "--format=%s", commit)}: ${bien} de ${r.length}`);
      for (const x of r.filter((x) => !x.pasa)) console.log(`  ✗ ${x.nombre}\n    ${x.vio}`);
      appendFileSync(join(import.meta.dir, "resultados.jsonl"), JSON.stringify({ commit, fecha: git("log", "-1", "--format=%cI", commit), medido: new Date().toISOString(), resultados: r }) + "\n");
    } finally { rmSync(codigo, { recursive: true, force: true }); }
  }
  process.exit(ultimo ? 1 : 0);
}
