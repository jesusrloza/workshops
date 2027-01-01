// El tablero: lee la cola firmada, la tabla y git, y los enseña. Solo mira: para firmar, la terminal.
// Uso: bun scripts/tablero.ts  (http://localhost:4000, o el puerto de PORT)
import { CUPO, abrirCola, elegir, estadosDe, filas, leerCola, sh } from "./cola";

const db = await abrirCola();

async function tablero() {
  const tareas = await leerCola();
  const porTicket = new Map(filas(db).map((f) => [f.ticket, f]));
  const esperan = new Map(elegir(tareas, estadosDe(db)).esperan.map((e) => [e.ticket, e.motivo]));
  return {
    cupo: CUPO, ahora: Date.now(),
    tareas: await Promise.all(tareas.map(async (t) => {
      const f = porTicket.get(t.ticket);
      const diff = f && f.estado !== "hecha" ? (await sh(["git", "diff", "--shortstat", `main...${t.rama}`, "--", ".", ":!docs/pr"])).out : "";
      return {
        ticket: t.ticket, titulo: t.titulo, rama: t.rama, archivos: t.archivos,
        estado: f?.estado ?? "cola", motivo: f?.motivo || esperan.get(t.ticket) || "", paso: f?.paso ?? "",
        costo: f?.costo ?? 0, rondas: f?.rondas ?? 0, verde: f?.verde ?? null, riesgo: f?.riesgo ?? "",
        inicio: f?.inicio ?? null, fin: f?.fin ?? null,
        mas: Number(diff.match(/(\d+) insertion/)?.[1] ?? 0), menos: Number(diff.match(/(\d+) deletion/)?.[1] ?? 0),
      };
    })),
  };
}

const s = Bun.serve({
  hostname: "127.0.0.1",
  port: Number(process.env.PORT ?? 4000),
  routes: {
    "/": new Response(Bun.file(new URL("tablero.html", import.meta.url))),
    "/api/tablero": async () => {
      try { return Response.json(await tablero()); }
      catch (e) { return Response.json({ error: (e as Error).message }, { status: 500 }); }
    },
  },
});
console.log(`Tablero en http://localhost:${s.port}`);
