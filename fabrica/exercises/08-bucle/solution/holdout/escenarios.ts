// Escenarios ocultos: recorridos de una persona, medidos desde fuera (HTTP y páginas). Ningún agente de la línea los lee.
// Cada uno sale de una promesa escrita (spec, decisión o ticket), no del código.
import type { Bodega } from "./holdout";

export type Escenario = { id: string; nombre: string; promesa: string; correr: (abrir: (o?: Opciones) => Promise<Bodega>) => Promise<void> };
export type Opciones = { hoy?: string; reloj?: string; sql?: string };

function espera(ok: unknown, que: string): asserts ok { if (!ok) throw new Error(que); }
const igual = (visto: unknown, esperado: unknown, que: string) => espera(Bun.deepEquals(visto, esperado), `${que}: esperaba ${JSON.stringify(esperado)} y vio ${JSON.stringify(visto)}`);

// Contraste WCAG de cada texto visible con su fondo; devuelve los que no llegan a 4.5.
const CONTRASTE = `(() => {
  const rgb = (c) => c.match(/[\\d.]+/g).map(Number);
  const luz = (c) => rgb(c).slice(0, 3).map((v) => (v /= 255) <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4).reduce((s, v, i) => s + v * [.2126, .7152, .0722][i], 0);
  const fondo = (e) => { for (; e; e = e.parentElement) { const c = getComputedStyle(e).backgroundColor; if (rgb(c)[3] !== 0) return c; } return "rgb(255, 255, 255)"; };
  const malos = [], w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  while (w.nextNode()) { const e = w.currentNode.parentElement;
    if (!w.currentNode.data.trim() || !e.checkVisibility() || /SCRIPT|STYLE|OPTION/.test(e.tagName)) continue;
    const [a, b] = [luz(getComputedStyle(e).color), luz(fondo(e))].sort((x, y) => y - x);
    if ((a + .05) / (b + .05) < 4.5) malos.push(w.currentNode.data.trim()); }
  return malos; })()`;
const prestarEnPagina = (n: number) => `[...document.querySelectorAll("#lista li")].find((l) => l.dataset.herramienta === "${n}").querySelector("button").click()`;

export const escenarios: Escenario[] = [
  {
    id: "noche", nombre: "Devolver a las 23:30 del día que vence no cuesta nada", promesa: "spec 03, decisión 4: la bodega está en Ciudad de México",
    correr: async (abrir) => {
      let b = await abrir({ reloj: "2026-12-01T18:00:00Z" });
      const p = await b.post("/api/prestamos", { herramienta: 1, socio: 1 });
      b = await b.reabrir({ reloj: "2026-12-09T05:30:00Z" });
      igual((await b.post("/api/devoluciones", { prestamo: p.datos.id })).datos, { multa: 0 }, "la multa");
    },
  },
  {
    id: "vuelta", nombre: "Ana se lleva una herramienta, la devuelve y Luis se la puede llevar", promesa: "tickets #2 y #4",
    correr: async (abrir) => {
      const b = await abrir({ hoy: "2026-12-01" });
      const v = await b.pagina("/");
      await v.hasta(`document.querySelector("#lista li button")`);
      await v.js(prestarEnPagina(1));
      await v.hasta(`document.querySelector("#mensaje").textContent.includes("Prestada")`);
      await v.ir("/cuenta?socio=1");
      await v.hasta(`document.querySelector("#detalle button")`);
      await v.js(`document.querySelector("#detalle button").click()`);
      await v.hasta(`document.querySelector("dialog").open`);
      await v.js(`document.querySelector("#confirmar").click()`);
      await v.hasta(`document.body.innerText.includes("devuelta")`);
      igual((await b.post("/api/prestamos", { herramienta: 1, socio: 2 })).estado, 201, "el préstamo de Luis");
    },
  },
  {
    id: "ayer", nombre: "Con la página abierta desde ayer, se cobra lo que dice la pantalla", promesa: "ticket #2: la multa se ve antes de confirmar",
    correr: async (abrir) => {
      let b = await abrir({ hoy: "2026-12-01" });
      await b.post("/api/prestamos", { herramienta: 1, socio: 1 });
      b = await b.reabrir({ hoy: "2026-12-08" });
      const v = await b.pagina("/cuenta?socio=1");
      await v.hasta(`document.querySelector("#detalle button")`);
      await v.js(`document.querySelector("#detalle button").click()`);
      await v.hasta(`document.querySelector("dialog").open`);
      const dicho = await v.js(`document.querySelector("dialog").innerText`) as string;
      espera(dicho.includes("no hay multa"), "la pantalla no dijo que no había multa");
      b = await b.reabrir({ hoy: "2026-12-10" });   // pasan dos días con la pregunta abierta
      await v.js(`document.querySelector("#confirmar").click()`);
      await Bun.sleep(1000);
      const { deuda } = await b.get("/api/socios/1");
      igual(deuda, 0, "la pantalla prometió «no hay multa»; la deuda");
    },
  },
  {
    id: "bloqueo", nombre: "Con 50 pesos de multas no se presta, y la cuenta dice por qué", promesa: "spec 03, punto 5",
    correr: async (abrir) => {
      let b = await abrir({ hoy: "2026-12-01" });
      const p = await b.post("/api/prestamos", { herramienta: 1, socio: 1 });
      b = await b.reabrir({ hoy: "2026-12-13" });
      await b.post("/api/devoluciones", { prestamo: p.datos.id });
      igual((await b.post("/api/prestamos", { herramienta: 2, socio: 1 })).estado, 409, "el préstamo");
      const v = await b.pagina("/cuenta?socio=1");
      await v.hasta(`/multas/.test(document.querySelector("#estado").innerText) && /50/.test(document.querySelector("#estado").innerText)`);
    },
  },
  {
    id: "vieja", nombre: "Una multa negativa vieja no tapa una deuda de verdad", promesa: "spec 03, «A quién afecta»",
    correr: async (abrir) => {
      const b = await abrir({ hoy: "2026-12-20", sql: `
        INSERT INTO prestamos (herramienta, socio, desde, vence, devuelto) VALUES (1, 1, '2026-10-01', '2026-10-08', '2026-10-01'), (2, 1, '2026-12-07', '2026-12-14', NULL);
        INSERT INTO multas (socio, prestamo, monto) VALUES (1, 1, -70);` });
      igual((await b.post("/api/devoluciones", { prestamo: 2 })).datos, { multa: 60 }, "la multa");
      igual((await b.post("/api/prestamos", { herramienta: 3, socio: 1 })).estado, 409, "con 60 de multas, el préstamo");
    },
  },
  {
    id: "oscuro", nombre: "De noche se lee todo, en las dos páginas y con algo prestado", promesa: "ticket #8 y las decisiones de la cuenta",
    correr: async (abrir) => {
      const b = await abrir({ hoy: "2026-12-01" });
      await b.post("/api/prestamos", { herramienta: 1, socio: 1 });
      for (const [ruta, listo] of [["/", "#lista li"], ["/cuenta?socio=1", "#detalle li"]]) {
        const v = await b.pagina(ruta, { oscuro: true });
        await v.hasta(`document.querySelector("${listo}")`);
        igual(await v.js(CONTRASTE), [], `textos con poco contraste en ${ruta}`);
      }
    },
  },
  {
    id: "teclado", nombre: "Con el teclado, después de prestar se sigue donde se estaba", promesa: "decisiones de la cuenta: el foco no se pierde al repintar",
    correr: async (abrir) => {
      const b = await abrir({ hoy: "2026-12-01" });
      const v = await b.pagina("/");
      await v.hasta(`document.querySelector("#lista li button")`);
      await v.js(`document.querySelector("#lista li button").focus()`);
      await v.js(`document.activeElement.click()`);
      await v.hasta(`document.querySelector("#mensaje").textContent.includes("Prestada")`);
      await Bun.sleep(300);
      espera(await v.js(`document.activeElement !== document.body`), "el foco volvió al principio de la página");
    },
  },
  {
    id: "dos", nombre: "Dos personas piden la misma: la segunda ve por qué no", promesa: "una herramienta no se presta dos veces",
    correr: async (abrir) => {
      const b = await abrir({ hoy: "2026-12-01" });
      const v = await b.pagina("/");
      await v.hasta(`document.querySelector("#lista li button")`);
      await b.post("/api/prestamos", { herramienta: 1, socio: 2 });   // Luis, desde otra computadora
      await v.js(prestarEnPagina(1));
      await v.hasta(`document.querySelector("#mensaje").textContent.includes("ya está prestada")`);
      await v.hasta(`document.querySelector("#lista li").innerText.includes("prestada")`);
    },
  },
  {
    id: "csv", nombre: "El CSV dice lo mismo que la pantalla", promesa: "tickets #10 y #13",
    correr: async (abrir) => {
      const b = await abrir({ hoy: "2026-12-01" });
      await b.post("/api/prestamos", { herramienta: 3, socio: 1 });
      const v = await b.pagina("/");
      await v.hasta(`document.querySelector("#lista li")`);
      const enlace = await v.js(`document.querySelector('a[href*="csv"]')?.href ?? ""`) as string;
      espera(enlace, "la portada no tiene enlace al CSV");
      const filas = (await (await fetch(enlace)).text()).trim().split("\r\n").slice(1);
      igual(filas.length, await v.js(`document.querySelectorAll("#lista li").length`), "las filas");
      espera(filas[2].includes("Sierra") && filas[2].endsWith('"1"'), `la sierra sale como libre: ${filas[2]}`);
    },
  },
  {
    id: "incompleta", nombre: "Un pedido incompleto recibe una explicación, no un error 500", promesa: "decisiones: ningún fallo deja un botón muerto",
    correr: async (abrir) => {
      const b = await abrir({ hoy: "2026-12-01" });
      for (const [ruta, cuerpo] of [["/api/prestamos", { herramienta: 1 }], ["/api/devoluciones", {}]] as const) {
        const { estado } = await b.post(ruta, cuerpo);
        espera(estado >= 400 && estado < 500, `${ruta} con un dato de menos responde ${estado}`);
      }
    },
  },
];
