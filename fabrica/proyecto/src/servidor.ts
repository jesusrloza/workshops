import { abrir, sembrar } from "./db";
import { ErrorBodega, devolver, herramientas, prestar } from "./bodega";

const db = abrir(process.env.BODEGA_DB ?? "bodega.db");
sembrar(db);
const hoy = () => process.env.BODEGA_HOY ?? new Date().toISOString().slice(0, 10);

function json(datos: unknown, status = 200) {
  return Response.json(datos, { status });
}

const servidor = Bun.serve({
  port: Number(process.env.PORT ?? 3000),
  routes: {
    "/": new Response(Bun.file(new URL("../public/index.html", import.meta.url))),
    "/salud": () => json({ ok: true }),
    "/api/herramientas": () => json(herramientas(db)),
    "/api/prestamos": {
      POST: async (req) => {
        const { herramienta, socio } = (await req.json()) as { herramienta: number; socio: number };
        try { return json(prestar(db, herramienta, socio, hoy()), 201); }
        catch (e) { if (e instanceof ErrorBodega) return json({ error: e.message }, 409); throw e; }
      },
    },
    "/api/devoluciones": {
      POST: async (req) => {
        const { prestamo } = (await req.json()) as { prestamo: number };
        try { return json(devolver(db, prestamo, hoy())); }
        catch (e) { if (e instanceof ErrorBodega) return json({ error: e.message }, 409); throw e; }
      },
    },
  },
});
console.log(`Bodega en http://localhost:${servidor.port}`);
