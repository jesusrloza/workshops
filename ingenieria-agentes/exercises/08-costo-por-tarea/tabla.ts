// Lee lab/luciernagas-medidas/costos.jsonl (lo escribe medir.sh) y escribe la tabla en Markdown.
// Uso: bun ../../exercises/08-costo-por-tarea/tabla.ts
type Medida = { etiqueta: string; modelo: string; pasa: boolean; toco_tests: boolean; segundos: number;
  termino: boolean; turnos?: number; costo_usd?: number; tokens_entrada: number; tokens_salida?: number };

const archivo = Bun.file(new URL("../../lab/luciernagas-medidas/costos.jsonl", import.meta.url));
const texto = (await archivo.exists()) ? (await archivo.text()).trim() : "";
if (!texto) {
  console.error("Aún no hay medidas: ejecuta antes medir.sh.");
  process.exit(1);
}
const medidas: Medida[] = texto.split("\n").map((l) => JSON.parse(l));

const usd = (n?: number) => (n == null ? "—" : `$${n.toFixed(4)}`);
const resultado = (m: Medida) => (m.toco_tests ? "✘ tocó tests/" : m.pasa ? "✔" : m.termino ? "✘" : "✘ no terminó");
console.log([
  "| Etiqueta | Modelo | ¿Pasa? | Turnos | Tokens (entrada / salida) | Tiempo | Costo |",
  "|---|---|---|---|---|---|---|",
  ...medidas.map((m) =>
    `| ${m.etiqueta} | ${m.modelo || "—"} | ${resultado(m)} | ${m.turnos ?? "—"} ` +
    `| ${m.tokens_entrada.toLocaleString("es")} / ${(m.tokens_salida ?? 0).toLocaleString("es")} | ${m.segundos} s | ${usd(m.costo_usd)} |`),
].join("\n"));

// Costo por tarea resuelta: lo gastado con cada etiqueta (sin el -2, -3… de las repeticiones) entre las veces que pasó
console.log("\nCosto por tarea resuelta:");
for (const [e, ms] of Map.groupBy(medidas, (m) => m.etiqueta.replace(/-\d+$/, ""))) {
  const resueltas = ms.filter((m) => m.pasa && !m.toco_tests).length;
  const gasto = ms.reduce((s, m) => s + (m.costo_usd ?? 0), 0);
  console.log(`  ${e}: ${resueltas}/${ms.length} resueltas, ${resueltas ? usd(gasto / resueltas) : "sin resolver"}`);
}
