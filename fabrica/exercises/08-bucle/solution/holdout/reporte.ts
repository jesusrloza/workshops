// El reporte de la semana: junta la cola (.git/cola.db), git, los escenarios ocultos y los minutos que anotaste, y escribe reporte.html.
// Uso: bun reporte.ts [días]   (7 si no dices nada)
import { Database } from "bun:sqlite";
import { existsSync, readFileSync } from "node:fs";
import { join, resolve } from "node:path";

export type Medida = { commit: string; medido: string; resultados: { id: string; nombre: string; pasa: boolean }[] };

/** De cada escenario que falla hoy: ¿es algo que se rompió o algo que nunca funcionó? Las medidas van de la más vieja a la más nueva. */
export function pendientes(medidas: Medida[]) {
  const hoy = medidas.at(-1)?.resultados.filter((r) => !r.pasa) ?? [];
  return hoy.map((r) => {
    const veces = medidas.map((m) => ({ commit: m.commit, pasa: m.resultados.find((x) => x.id === r.id)?.pasa }));
    const buena = veces.findLastIndex((v) => v.pasa);
    return { ...r, rompio: buena < 0 ? null : veces[buena + 1].commit };
  });
}

/** Minutos por ticket: líneas «ticket,minutos», sumadas. Lo que no se entiende se dice, no se ignora. */
export function leerMinutos(texto: string) {
  const m = new Map<number, number>();
  for (const l of texto.split("\n").map((l) => l.trim()).filter(Boolean)) {
    const [, t, n] = l.match(/^#?(\d+)\s*,\s*(\d+(?:\.\d+)?)$/) ?? [];
    if (!t) throw new Error(`minutos.csv: no entiendo «${l}» (espero ticket,minutos)`);
    m.set(+t, (m.get(+t) ?? 0) + +n);
  }
  return m;
}

const esc = (s: unknown) => String(s).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const usd = (n: number) => `${n.toFixed(2)} USD`;
const tiempo = (ms: number) => { const m = ms / 60_000; return m < 1 ? `${Math.round(ms / 1000)} s` : m < 90 ? `${Math.round(m)} min` : `${(m / 60).toFixed(1)} h`; };

if (import.meta.main) {
  const aqui = import.meta.dir, repo = resolve(process.env.BODEGA ?? join(aqui, "../bodega"));
  const dias = Number(process.argv[2] ?? 7), desde = Date.now() - dias * 86_400_000;
  if (!(dias > 0)) { console.error("uso: bun reporte.ts [días]"); process.exit(1); }
  const git = (...a: string[]) => {
    const r = Bun.spawnSync(["git", "-C", repo, ...a]);
    if (!r.success) throw new Error(r.stderr.toString().trim());
    return r.stdout.toString().trim();
  };

  type Fila = { ticket: number; estado: string; motivo: string; costo: number; rondas: number; riesgo: string; inicio: number; fin: number | null };
  const db = new Database(resolve(repo, git("rev-parse", "--git-common-dir"), "cola.db"), { readonly: true });
  const historia = git("log", "--first-parent", "--reverse", "--format=%h%x09%ct%x09%s", "main").split("\n").map((l) => l.split("\t"));
  const minutos = existsSync(join(aqui, "minutos.csv")) ? leerMinutos(readFileSync(join(aqui, "minutos.csv"), "utf8")) : new Map<number, number>();
  const tareas = (db.query("SELECT * FROM tareas WHERE inicio >= ? ORDER BY inicio, ticket").all(desde) as Fila[]).map((f) => {
    const union = historia.find(([, , s]) => s.startsWith("Une cola-") && s.endsWith(`(#${f.ticket})`));
    return { ...f, trabaja: (f.fin ?? Date.now()) - f.inicio, espera: union && f.fin ? Math.max(0, +union[1] * 1000 - f.fin) : null, minutos: minutos.get(f.ticket) ?? null };
  });

  // Un commit medido dos veces cuenta una, con la última medida; el orden es el de main.
  const porCommit = new Map<string, Medida>();
  const archivo = join(aqui, "resultados.jsonl");
  if (existsSync(archivo)) for (const l of readFileSync(archivo, "utf8").trim().split("\n")) { const m = JSON.parse(l) as Medida; porCommit.set(m.commit, m); }
  const medidas = historia.filter(([c]) => porCommit.has(c)).map(([c, , asunto]) => ({ ...porCommit.get(c)!, asunto }));
  if (!medidas.length) { console.error("reporte: no hay medidas; corre antes bun holdout.ts"); process.exit(1); }
  const ultima = medidas.at(-1)!, bien = ultima.resultados.filter((r) => r.pasa).length, total = ultima.resultados.length;
  const faltan = pendientes(medidas);

  const hechas = tareas.filter((t) => t.estado === "hecha"), costo = tareas.reduce((s, t) => s + t.costo, 0);
  const anotadas = hechas.filter((t) => t.minutos !== null), mins = anotadas.reduce((s, t) => s + t.minutos!, 0);
  const reverts = git("log", "--format=%h", `--since=${new Date(desde).toISOString()}`, "--grep=^Revert", "main").split("\n").filter(Boolean).length;
  const repetidas = git("branch", "--list", "cola-*-intento-*").split("\n").filter(Boolean).length;
  const detenidas = tareas.filter((t) => t.estado === "detenida").length;
  const maximo = Math.max(...tareas.map((t) => t.trabaja + (t.espera ?? 0)), 1);
  const nombre = (s: string) => esc(s.replace(/^Une (cola|hilo)-\d+-/, "").replace(/\s*\(.*$/, "").replaceAll("-", " "));

  const dato = (n: string, que: string, nota: string) => `<div><dt>${que}</dt><dd><b>${n}</b> ${nota}</dd></div>`;
  const pagina = `<!doctype html>
<html lang="es">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>La semana de Bodega</title>
<style>
:root { color-scheme: light dark; --fondo: light-dark(#f4f1ea, #17150f); --papel: light-dark(#fff, #242018); --tinta: light-dark(#231f16, #f3eddd); --suave: light-dark(#645c4b, #b8ae97); --raya: light-dark(#d8d0be, #443d2e);
  --tu: light-dark(#6d28d9, #8b5cf6); --linea: light-dark(#b45309, #d97706); --bien: light-dark(#166534, #86efac); --bien-f: light-dark(#dcfce7, #14321f); --mal: light-dark(#b91c1c, #fca5a5); --mal-f: light-dark(#fee2e2, #451a1a); }
* { box-sizing: border-box; }
body { margin: 0 auto; max-width: 1080px; padding: 36px clamp(16px, 4vw, 40px) 64px; background: var(--fondo); color: var(--tinta); font: 16px/1.5 system-ui, sans-serif; }
h1 { font-size: 32px; line-height: 1.1; margin: 0; } h2 { font-size: 21px; margin: 44px 0 4px; } p { margin: 4px 0 14px; max-width: 70ch; } .suave { color: var(--suave); }
dl.datos { display: grid; grid-template-columns: repeat(auto-fit, minmax(190px, 1fr)); gap: 20px 32px; margin: 28px 0 0; padding: 20px 0; border-block: 1px solid var(--raya); }
.datos dt { font-weight: 600; } .datos dd { margin: 0; color: var(--suave); font-size: 14.5px; } .datos b { display: block; color: var(--tinta); font-size: 32px; line-height: 1.2; }
.toca { list-style: none; margin: 0; padding: 0; } .toca li { background: var(--papel); border: 1px solid var(--raya); border-radius: 8px; padding: 12px 16px; margin-bottom: 8px; } .toca span { display: block; color: var(--suave); font-size: 14.5px; } .toca .rompio { color: var(--mal); }
.ancho { overflow-x: auto; } table { border-collapse: collapse; font-size: 14.5px; } th { font-weight: 600; text-align: left; } caption { text-align: left; }
.mapa { width: 100%; border-spacing: 2px; border-collapse: separate; } .mapa .col { vertical-align: bottom; } .mapa thead th { vertical-align: top; font-size: 13px; line-height: 1.25; padding: 0 2px 6px; min-width: 66px; text-align: center; } .mapa tbody th { font-weight: 400; padding: 4px 12px 4px 0; min-width: 230px; }
.barra { display: block; margin: 4px auto 0; width: 24px; background: var(--linea); border-radius: 4px 4px 0 0; } .mapa td { text-align: center; border-radius: 4px; font-weight: 700; height: 32px; }
.si { background: var(--bien-f); color: var(--bien); } .no { background: var(--mal-f); color: var(--mal); }
.tiempos { width: 100%; } .tiempos td, .tiempos th { padding: 8px 14px 8px 0; border-bottom: 1px solid var(--raya); white-space: nowrap; } .tiempos .t { width: 45%; min-width: 220px; } .num { text-align: right; font-variant-numeric: tabular-nums; }
.pista { display: flex; gap: 2px; height: 18px; } .pista i { display: block; min-width: 3px; background: var(--linea); } .pista i + i { background: var(--tu); } .pista i:last-child { border-radius: 0 4px 4px 0; }
.leyenda i { display: inline-block; width: 12px; height: 12px; border-radius: 3px; background: var(--linea); margin: 0 6px 0 0; } .leyenda i.tu { background: var(--tu); margin-left: 18px; }
</style>
<h1>La semana de Bodega</h1>
<p class="suave">Últimos ${dias} días · main en <code>${esc(ultima.commit)}</code> · generado el ${new Date().toLocaleDateString("es-MX", { day: "numeric", month: "long", year: "numeric" })}</p>
<dl class="datos">
${dato(`${bien} de ${total}`, "Escenarios que pasan", "medidos desde fuera, en main")}
${dato(hechas.length ? usd(costo / hechas.length) : "—", "Costo por tarea en main", `${usd(costo)} entre ${hechas.length}, con las detenidas`)}
${dato(anotadas.length ? `${(mins / anotadas.length).toFixed(1)} min` : "sin anotar", "Tus minutos por tarea", `anotados en ${anotadas.length} de ${hechas.length}`)}
${dato(String(detenidas + repetidas + reverts), "Tropiezos", `${detenidas} detenidas, ${repetidas} repetidas, ${reverts} revertidas`)}
</dl>
<h2>Lo que te toca</h2>
<p class="suave">Lo que falla hoy, contado como lo vive una persona. Lo que se rompió va antes que lo que nunca funcionó.</p>
<ul class="toca">${faltan.sort((a, b) => Number(!a.rompio) - Number(!b.rompio)).map((f) => `<li><b>${esc(f.nombre)}</b><span${f.rompio ? ` class="rompio">Se rompió en ${esc(f.rompio)}` : ">Nunca ha pasado"}</span></li>`).join("") || "<li>Nada: pasan todos. Toca escribir escenarios nuevos.</li>"}</ul>
<h2>Qué funciona después de cada unión</h2>
<p class="suave">Una columna por commit medido de main; la barra es cuántos escenarios pasan.</p>
<div class="ancho" tabindex="0" role="region" aria-label="Escenarios por commit"><table class="mapa"><thead><tr><td></td>${medidas.map((m) => { const n = m.resultados.filter((r) => r.pasa).length; return `<td class="col">${n}<span class="barra" style="height:${n * 8}px"></span></td>`; }).join("")}</tr>
<tr><td></td>${medidas.map((m) => `<th scope="col" title="${esc(m.commit)} ${esc(m.asunto)}">${nombre(m.asunto)}</th>`).join("")}</tr></thead>
<tbody>${ultima.resultados.map((r) => `<tr><th scope="row">${esc(r.nombre)}</th>${medidas.map((m) => { const x = m.resultados.find((y) => y.id === r.id); return x ? `<td class="${x.pasa ? "si" : "no"}"><span aria-label="${x.pasa ? "pasa" : "falla"}" role="img">${x.pasa ? "✓" : "✗"}</span></td>` : "<td>·</td>"; }).join("")}</tr>`).join("")}</tbody></table></div>
<h2>En qué se fue el tiempo</h2>
<p class="leyenda"><i></i>trabaja la línea <i class="tu"></i>espera tu firma</p>
<div class="ancho" tabindex="0" role="region" aria-label="Tiempo y costo por tarea"><table class="tiempos"><thead><tr><th scope="col">Tarea</th><th scope="col" class="t">Tiempo</th><th scope="col" class="num">Línea</th><th scope="col" class="num">Espera</th><th scope="col" class="num">Costo</th><th scope="col" class="num">Rondas</th><th scope="col">Riesgo</th><th scope="col" class="num">Tus min</th></tr></thead>
<tbody>${tareas.map((t) => `<tr><th scope="row">#${t.ticket}</th><td class="t"><div class="pista" style="width:${(100 * (t.trabaja + (t.espera ?? 0))) / maximo}%"><i style="flex:${t.trabaja}"></i>${t.espera ? `<i style="flex:${t.espera}"></i>` : ""}</div></td><td class="num">${tiempo(t.trabaja)}</td><td class="num">${t.espera === null ? esc(t.estado) : tiempo(t.espera)}</td><td class="num">${t.costo.toFixed(2)}</td><td class="num">${t.rondas}</td><td>${esc(t.riesgo || "—")}</td><td class="num">${t.minutos ?? "—"}</td></tr>`).join("")}</tbody></table></div>
</html>
`;
  await Bun.write(join(aqui, "reporte.html"), pagina);
  console.log(`${bien} de ${total} escenarios · ${hechas.length} tareas, ${usd(costo)} · tus minutos: ${anotadas.length ? mins : "sin anotar"} · ${detenidas} detenidas, ${repetidas} repetidas, ${reverts} revertidas`);
  for (const f of faltan) console.log(`  ✗ ${f.nombre}${f.rompio ? ` (se rompió en ${f.rompio})` : ""}`);
  console.log(`reporte: ${join(aqui, "reporte.html").replace(resolve(aqui, "../..") + "/", "")}`);
}
