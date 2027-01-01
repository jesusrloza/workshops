// Servidor del juego: sirve el cliente, recibe direcciones por WebSocket y envía el estado 20 veces por segundo.
import { crearCubeta, permitir, type Cubeta } from "./limitador";
import { avanzar, crearPartida, dirigir, foto, ganador, nuevaRonda, salir, unir } from "./motor";

const PUERTO = Number(process.env.PUERTO ?? 4321);
const TICK_MS = 50;
const MAX_MENSAJES = 20; // por conexión y segundo
const partida = crearPartida();
const publico = new URL("../public/", import.meta.url);

const servidor = Bun.serve<{ id: string; nombre: string; cubeta: Cubeta }>({
  port: PUERTO,
  async fetch(req, srv) {
    const url = new URL(req.url);
    if (url.pathname === "/ws") {
      const nombre = url.searchParams.get("nombre") ?? "";
      return srv.upgrade(req, { data: { id: crypto.randomUUID(), nombre, cubeta: crearCubeta(MAX_MENSAJES, performance.now()) } })
        ? undefined
        : new Response("Se esperaba un WebSocket", { status: 400 });
    }
    if (url.pathname === "/salud") return Response.json({ ok: true, jugadores: partida.jugadores.size });
    const ruta = url.pathname === "/" ? "index.html" : url.pathname.slice(1);
    if (ruta.includes("..")) return new Response("No", { status: 400 });
    const archivo = Bun.file(new URL(ruta, publico));
    return (await archivo.exists()) ? new Response(archivo) : new Response("No encontrado", { status: 404 });
  },
  websocket: {
    open(ws) {
      if (!unir(partida, ws.data.id, ws.data.nombre)) {
        ws.close(1013, "La partida está llena"); // 1013: inténtalo más tarde
        return;
      }
      ws.subscribe("partida");
      ws.send(JSON.stringify({ tu: ws.data.id }));
    },
    message(ws, msg) {
      if (!permitir(ws.data.cubeta, performance.now())) return; // antes del parse: lo ignorado no cuesta
      try {
        const { x, y } = JSON.parse(String(msg));
        dirigir(partida, ws.data.id, { x: Number(x) || 0, y: Number(y) || 0 });
      } catch {
        // un mensaje mal formado se ignora: el servidor manda
      }
    },
    close(ws) {
      salir(partida, ws.data.id);
    },
  },
});

setInterval(() => {
  avanzar(partida, TICK_MS / 1000);
  const g = ganador(partida);
  if (g) {
    servidor.publish("partida", JSON.stringify({ ganador: g.nombre }));
    nuevaRonda(partida);
  }
  servidor.publish("partida", JSON.stringify(foto(partida)));
}, TICK_MS);

console.log(`Luciérnagas en http://localhost:${servidor.port}`);
