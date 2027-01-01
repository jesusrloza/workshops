---
name: verify
description: Comprueba un cambio de Bodega usándola como un socio (página y API reales, sin pantalla, base en memoria). Úsala tras cambiar src/ o public/, o cuando pidan verificar, probar o ver funcionando un cambio.
---

# Verificar un cambio en Bodega

Las pruebas y `bash scripts/check.sh` van aparte. Aquí se usa la app: pedir prestado, devolver, leer lo que ve el socio.

Hace falta `bun` (probado con 1.4.4) y, solo para la página, `Bun.WebView` con Chrome o Chromium. No hay nada que instalar.

## Reglas

- Siempre `BODEGA_DB=:memory:`. Sin eso el servidor escribe en `bodega.db`, que puede tener datos reales.
- Siempre `BODEGA_HOY`, para que las fechas no dependan del día ni de la hora.
- Cada bloque arranca el servidor de verdad en un puerto libre, con los datos de ejemplo (herramientas 1 a 8; socios 1 Ana, 2 Luis, 3 Bea), y lo cierra al terminar. Cada ejecución empieza de cero.
- El día se cambia dentro del bloque: reiniciar el servidor borra la base en memoria.

## Pasos

1. Mira qué cambió: `git status --short && git diff HEAD` (si ya hay commit, `git diff main...HEAD`).
2. Elige el recorrido en la tabla y adapta las líneas entre `RECORRIDO` y `FIN` para que pasen por lo que cambió. Si el cambio añade una ruta o un botón, úsalo ahí.
3. Incluye al menos un caso que deba fallar, relacionado con el cambio.
4. Ejecuta el bloque desde la raíz del repo y enseña la salida tal cual, también si algo sale mal.

| Cambió | Recorrido | Debe fallar |
|---|---|---|
| `src/bodega.ts` | API: prestar y devolver | herramienta ya prestada, tercer préstamo, devolver dos veces |
| `src/multas.ts` | API: devolver a tiempo, tarde y antes de tiempo | un socio que debe 50 o más pide otra herramienta |
| `src/servidor.ts` | API: la ruta que cambió | la misma ruta con un id que no existe |
| `src/db.ts` | API: `ver("/api/herramientas")` y un préstamo | socio o herramienta que no existe |
| `public/index.html` | Página | el tercer préstamo muestra el error al socio |

Si el cambio toca servidor y página, ejecuta los dos bloques.

## API

```bash
BODEGA_DB=:memory: BODEGA_HOY=2026-12-01 timeout 60 bun -e '
const libre = Bun.serve({ port: 0, fetch: () => new Response() });
process.env.PORT = String(libre.port); await libre.stop(true);
await import("./src/servidor.ts");
const pedir = async (ruta, espera, opciones) => {
  const r = await fetch(`http://localhost:${process.env.PORT}${ruta}`, opciones);
  if (r.status !== espera) process.exitCode = 1;
  console.log(r.status === espera ? "ok   " : "FALLA", process.env.BODEGA_HOY, ruta, opciones?.body ?? "", "->", r.status, await r.text());
};
const ver = (ruta, espera = 200) => pedir(ruta, espera);
const post = (ruta, datos, espera) => pedir(ruta, espera, { method: "POST", body: JSON.stringify(datos) });
const dia = (d) => { process.env.BODEGA_HOY = d; };

// RECORRIDO
await post("/api/prestamos", { herramienta: 1, socio: 1 }, 201);
await post("/api/prestamos", { herramienta: 1, socio: 2 }, 409);  // debe fallar: ya prestada
dia("2026-12-13");                                                // vencía el 8: 5 días tarde
await post("/api/devoluciones", { prestamo: 1 }, 200);            // multa 50
await post("/api/devoluciones", { prestamo: 1 }, 409);            // debe fallar: ya devuelta
await post("/api/prestamos", { herramienta: 2, socio: 1 }, 409);  // debe fallar: Ana bloqueada
await ver("/api/herramientas");                                   // la 1 vuelve a prestada: 0
// FIN
process.exit(process.exitCode ?? 0);
'; echo "salida: $?"
```

`ok` solo compara el código HTTP. Lee también el cuerpo: el monto de la multa, la fecha, el texto del error.

## Página

```bash
CAPTURA=$(mktemp -d)/bodega.png BODEGA_DB=:memory: BODEGA_HOY=2026-12-01 timeout 60 bun -e '
const libre = Bun.serve({ port: 0, fetch: () => new Response() });
process.env.PORT = String(libre.port); await libre.stop(true);
await import("./src/servidor.ts");
const v = new Bun.WebView({ width: 800, height: 700 });
const hasta = async (que, js) => {
  for (let i = 0; i < 50; i++) { if (await v.evaluate(js)) return console.log("ok   ", que); await Bun.sleep(100); }
  console.log("FALLA", que); process.exitCode = 1;
};
const socio = (id) => v.evaluate(`document.getElementById("socio").value = "${id}"`);
const prestar = (h) => v.click(`[data-herramienta="${h}"] button`);
const prestada = (h) => `document.querySelector("[data-herramienta=\\"${h}\\"]")?.innerText.includes("prestada")`;
const mensaje = (t) => `document.getElementById("mensaje").textContent.includes("${t}")`;
await v.navigate(`http://localhost:${process.env.PORT}/`);
await hasta("la lista carga", `document.querySelectorAll("#lista li").length === 8`);

// RECORRIDO
await socio(1);
await prestar(1);
await hasta("Ana se lleva el taladro", prestada(1));
await hasta("ve cuándo vence", mensaje("2026-12-08"));
await prestar(2);
await hasta("Ana se lleva la escalera", prestada(2));
await prestar(3);  // debe fallar: tercer préstamo
await hasta("la página le dice por qué no", mensaje("máximo 2"));
// FIN
console.log(await v.evaluate("document.body.innerText"));
await Bun.write(process.env.CAPTURA, await v.screenshot());
console.log("captura:", process.env.CAPTURA);
v.close();
process.exit(process.exitCode ?? 0);
'; echo "salida: $?"
```

Abre la captura y mírala: el texto no dice si algo se ve roto. Si no hay Chrome, el bloque da error; di que la página quedó sin verificar, no la des por buena con la API. Con Chrome en una ruta rara, pon `BUN_CHROME_PATH`.

## Informe

Pega la salida y di qué parte del cambio recorriste, qué caso debía fallar y si falló como debía, y qué no comprobaste.
