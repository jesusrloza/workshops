// Partida de prueba: arranca el servidor en un puerto libre, conecta jugadores falsos,
// juega unos segundos y mide cada cuánto llegan las fotos (deberían ser ~50 ms).
// Uso: bun partida.ts [--jugadores 20] [--segundos 5] [--umbral 75] [--json]
// Sale con 1 si el p99 del intervalo entre fotos supera el umbral (ms) o si algo falla.
import { parseArgs } from "node:util";

const { values } = parseArgs({
  options: {
    jugadores: { type: "string", default: "20" },
    segundos: { type: "string", default: "5" },
    umbral: { type: "string", default: "75" },
    json: { type: "boolean", default: false },
  },
});
const N = Number(values.jugadores), S = Number(values.segundos), UMBRAL = Number(values.umbral);
if (!(N >= 1 && S > 0 && UMBRAL > 0)) {
  console.error("Uso: bun partida.ts [--jugadores N] [--segundos S] [--umbral MS] [--json]");
  process.exit(2);
}

// El servidor, en un puerto libre (PUERTO=0): su primera línea dice cuál le tocó
const srv = Bun.spawn(["bun", "src/servidor.ts"], { env: { ...process.env, PUERTO: "0" }, stdout: "pipe", stderr: "inherit" });
const lector = srv.stdout.getReader();
let primera = "";
while (!primera.includes("\n")) {
  const { value, done } = await lector.read();
  if (done) break;
  primera += new TextDecoder().decode(value);
}
const puerto = primera.match(/localhost:(\d+)/)?.[1];
if (!puerto) {
  console.error("El servidor no arrancó. ¿Estás en la raíz del juego?");
  srv.kill();
  process.exit(1);
}

const intervalos: number[] = [];
const fotos = new Array(N).fill(0);
let puntos = 0;
const bots = Array.from({ length: N }, (_, i) => {
  const ws = new WebSocket(`ws://localhost:${puerto}/ws?nombre=bot-${i + 1}`);
  let anterior = 0;
  ws.onmessage = (e) => {
    const m = JSON.parse(String(e.data));
    if (!m.jugadores) return;
    const ahora = performance.now();
    if (anterior) intervalos.push(ahora - anterior);
    anterior = ahora;
    fotos[i]++;
    if (i === 0) puntos = m.jugadores.reduce((t: number, j: { puntos: number }) => t + j.puntos, 0);
  };
  ws.onopen = () => {
    const mover = () => ws.readyState === 1 && ws.send(JSON.stringify({ x: Math.round(Math.random() * 2 - 1), y: Math.round(Math.random() * 2 - 1) }));
    mover();
    setInterval(mover, 1000);
  };
  return ws;
});

await Bun.sleep(S * 1000);
for (const ws of bots) ws.close();
srv.kill();

const orden = intervalos.toSorted((a, b) => a - b);
const pct = (p: number) => orden[Math.min(orden.length - 1, Math.floor((p / 100) * orden.length))] ?? NaN;
const r = (v: number) => Math.round(v * 10) / 10;
const informe = {
  jugadores: N,
  segundos: S,
  fotos_por_jugador: Math.round(fotos.reduce((a, b) => a + b, 0) / N),
  intervalo_ms: { p50: r(pct(50)), p99: r(pct(99)), max: r(orden.at(-1) ?? NaN) },
  umbral_p99_ms: UMBRAL,
  puntos_totales: puntos,
  pasa: pct(99) <= UMBRAL,
};
if (values.json) console.log(JSON.stringify(informe));
else {
  console.log(`Partida de prueba: ${N} jugadores, ${S} s, ${informe.fotos_por_jugador} fotos por jugador`);
  console.log(`Intervalo entre fotos: p50 ${informe.intervalo_ms.p50} ms · p99 ${informe.intervalo_ms.p99} ms · máx ${informe.intervalo_ms.max} ms`);
  console.log(informe.pasa ? `✔ p99 dentro del umbral (${UMBRAL} ms)` : `✘ p99 por encima del umbral (${UMBRAL} ms)`);
}
process.exit(informe.pasa ? 0 : 1);
