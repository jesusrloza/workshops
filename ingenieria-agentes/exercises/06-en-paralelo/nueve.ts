// Conecta 9 jugadores a la vez al servidor del puerto 4399 y enseña quién se queda fuera.
for (let i = 0; i < 9; i++) {
  const w = new WebSocket(`ws://localhost:4399/ws?nombre=b${i}`);
  w.onclose = (e) => console.log(`b${i} cerrado`, e.code, e.reason);
}
await Bun.sleep(800);
console.log(await (await fetch("http://localhost:4399/salud")).text());
process.exit(0);
