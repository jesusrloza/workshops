// ¿Se ven todas las páginas como una sola cosa? Abre cada una con el mismo zoom, mide la letra y la posición de cada
// tipo de elemento y falla si alguno no vale lo mismo en todas. Uso: bun _shared/auditar-diseno.ts [ancho]
import { resolve } from "node:path";

const raiz = resolve(import.meta.dir, "..") + "/";
const paginas = ["index.html", "html-agentes/catalogo/index.html", "docs/plan-fabrica/propuestas.html", ...new Bun.Glob("*/docs/*.html").scanSync(raiz)].sort();

const LETRA = {
  texto: "body", párrafo: ".content > p", lista: ".content > ul > li", título: ".content > h1", "título de portada": ".hero h1", entrada: ".hero .lead",
  etiqueta: ".hero .eyebrow", h2: ".content > h2, .quick h2", "h2 de grupo": ".track h2", h3: ".content > h3", marca: ".brand", Talleres: ".home-link",
  menú: ".sidebar a:not([aria-current])", "grupo del menú": ".nav-group", objetivo: ".callout.goal", aviso: ".callout:not(.goal) p", terminal: ".code pre code",
  anatomía: ".parts li", tabla: ".table-wrap td", cabecera: ".table-wrap th", código: ".content > p > code", "pie de figura": ".content > figure > figcaption",
  pregunta: ".quiz legend", tarjeta: ".content .card strong", "texto de tarjeta": ".card-desc", anterior: ".pager a", fuente: ".src",
};
const CAJA = {
  "barra: alto": [".topbar", "height"], "marca: x": [".menu-btn + .brand", "left"], "menú: x": [".sidebar", "left"], "menú: ancho": [".sidebar", "width"],
  "texto: x": [".sidebar + main > .content", "left"], "texto: ancho": [".sidebar + main > .content:not(.home)", "width"], "título: y": [".content > h1", "top"],
  "portada: y": [".hero", "top"], "portada sin menú: x": ["main:not(.sidebar + main) .hero, .cab .hero", "left"], "portada sin menú: ancho": ["main:not(.sidebar + main) .hero, .cab .hero", "width"],
};
const medir = `(() => { const o = {};
  for (const [k, q] of Object.entries(${JSON.stringify(LETRA)})) { const e = document.querySelector(q); if (e) { const s = getComputedStyle(e);
    o[k] = [s.fontSize, ...(["marca", "Talleres", "título de portada", "entrada"].includes(k) ? [s.color === getComputedStyle(e.closest(".topbar, .hero")).color ? "color heredado" : "color propio"] : []), s.fontWeight, s.lineHeight, s.fontFamily.split(",")[0]].join(" "); } }
  for (const [k, [q, l]] of Object.entries(${JSON.stringify(CAJA)})) { const e = document.querySelector(q); if (e) o[k] = Math.round(e.getBoundingClientRect()[l]) + "px"; }
  return JSON.stringify(o); })()`;

const vistos: Record<string, Record<string, string[]>> = {};
await Promise.all([0, 1, 2, 3].map(async (i) => {
  const v = new Bun.WebView({ width: Number(process.argv[2] ?? 1520), height: 900 });
  for (let j = i; j < paginas.length; j += 4) {
    await v.navigate("file://" + raiz + paginas[j]);
    for (const [k, valor] of Object.entries(JSON.parse(await v.evaluate(medir) as string))) ((vistos[k] ??= {})[valor as string] ??= []).push(paginas[j]);
  }
  v.close();
}));
let mal = 0;
for (const [k, valores] of Object.entries(vistos)) {
  const orden = Object.entries(valores).sort((a, b) => b[1].length - a[1].length);
  if (orden.length === 1) continue;
  mal++;
  console.log(`≠ ${k}: lo normal es ${orden[0][0]} (${orden[0][1].length} páginas)`);
  for (const [valor, ps] of orden.slice(1)) console.log(`    ${valor}: ${ps.slice(0, 4).join(", ")}${ps.length > 4 ? ` y ${ps.length - 4} más` : ""}`);
}
console.log(mal ? `diseño: ${mal} medida(s) no coinciden` : `diseño: ${paginas.length} páginas, ${Object.keys(vistos).length} medidas, todas iguales`);
process.exit(mal ? 1 : 0);
