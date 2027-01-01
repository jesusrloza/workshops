// Contrato del hito 1 de la cuenta del socio (#4 y #6). Las pruebas salen tal cual del plan
// (docs/planes/cuenta-socio.html, «Hito 1»); la preparación, de su sección «Plan en cortes verticales».
import { afterAll, expect, test } from "bun:test";
import type { Database } from "bun:sqlite";
import { abrir, sembrar } from "../../src/db";
import { cuenta, devolver, prestar } from "../../src/bodega";

function nueva() {
  const db = abrir(":memory:");
  sembrar(db);
  return db;
}

/** Día 13: Ana debe 50 por el taladro, está bloqueada y aún tiene la escalera, vencida. */
function anaBloqueada() {
  const db = nueva();
  const taladro = prestar(db, 1, 1, "2026-12-01");
  prestar(db, 2, 1, "2026-12-01");
  devolver(db, taladro.id, "2026-12-13");
  return db;
}

// abrirPagina(db, hoy, ruta): guarda la base en un archivo temporal, arranca src/servidor.ts con
// BODEGA_DB y BODEGA_HOY, y abre la ruta en un Bun.WebView de 360 px. Hace falta Chrome.
const cerrar: (() => void)[] = [];
afterAll(() => cerrar.forEach((c) => c()));

async function abrirPagina(db: Database, hoy: string, ruta: string) {
  const dir = (await Bun.$`mktemp -d`.text()).trim();
  await Bun.write(`${dir}/bodega.db`, db.serialize());
  const srv = Bun.spawn(["bun", "src/servidor.ts"], {
    env: { ...process.env, BODEGA_DB: `${dir}/bodega.db`, BODEGA_HOY: hoy, PORT: "0" },
    stdout: "pipe",
  });
  let salida = "";
  const lector = srv.stdout.getReader();
  while (!/http:\/\/\S+:\d+/.test(salida)) {
    const { value, done } = await lector.read();
    if (done) throw new Error("el servidor no arrancó: " + salida);
    salida += new TextDecoder().decode(value);
  }
  const url = salida.match(/http:\/\/\S+:\d+/)![0];
  const v = new Bun.WebView({ headless: true, backend: "chrome", width: 360, height: 740 });
  cerrar.push(() => { v.close(); srv.kill(); Bun.spawnSync(["rm", "-rf", dir]); });
  async function hasta(js: string) {
    for (let i = 0; i < 100; i++) { if (await v.evaluate(js)) return; await Bun.sleep(50); }
    throw new Error("no llegó a pasar: " + js);
  }
  await v.navigate(url + ruta);
  return { v, url, hasta };
}

test("la cuenta dice que Ana está bloqueada por 50 y no suma la escalera que sigue fuera", () => {
  const c = cuenta(anaBloqueada(), 1, "2026-12-13");
  expect(c).toMatchObject({ puede: "bloqueado", deuda: 50, limite: 50, esperaCorreccion: false });
  expect(c.multas).toMatchObject([{ id: 1, herramienta: "Taladro percutor", diasTarde: 5, monto: 50 }]);
  expect(c.activos).toMatchObject([{ herramienta: "Escalera de 3 m", diasTarde: 5, multaHoy: 50 }]);
});

test("un socio sin préstamos tiene la cuenta vacía y uno desconocido se rechaza", () => {
  expect(cuenta(nueva(), 2, "2026-12-13")).toMatchObject({ puede: "si", deuda: 0, multas: [], activos: [] });
  expect(() => cuenta(nueva(), 99, "2026-12-13")).toThrow("socio desconocido");
});

test("la página muestra la cuenta de Ana en 360 px sin desplazamiento horizontal", async () => {
  const { v, hasta } = await abrirPagina(anaBloqueada(), "2026-12-13", "/cuenta?socio=1");
  await hasta(`document.body.innerText.includes("No puede llevarse herramientas")`);
  expect(await v.evaluate("document.body.innerText")).toContain("Si la devuelve hoy");
  expect(await v.evaluate("document.documentElement.scrollWidth <= innerWidth")).toBe(true);
}, 20_000);
