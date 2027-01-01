// Prueba el límite contra el servidor de verdad (puerto 4399): 20 mensajes «quieta» y, de golpe, 5 «a la derecha».
// Si el límite funciona, los 5 últimos se ignoran y la luciérnaga no se mueve.
const ws = new WebSocket("ws://localhost:4399/ws?nombre=inundadora");
let yo = "", x0: number | undefined, x1 = 0;
ws.onmessage = (e) => {
  const m = JSON.parse(String(e.data));
  if (m.tu) return void (yo = m.tu);
  const j = m.jugadores?.find((j: { id: string }) => j.id === yo);
  if (j) { x0 ??= j.x; x1 = j.x; }
};
await new Promise((r) => (ws.onopen = r));
for (let i = 0; i < 20; i++) ws.send(JSON.stringify({ x: 0, y: 0 }));
for (let i = 0; i < 5; i++) ws.send(JSON.stringify({ x: 1, y: 0 }));
await Bun.sleep(500);
console.log(`x al empezar: ${x0?.toFixed(1)} · x medio segundo después: ${x1.toFixed(1)} → ${x0 === x1 ? "quieta: los 5 se ignoraron" : "se movió: el límite no actuó"}`);
process.exit(x0 === x1 ? 0 : 1);
