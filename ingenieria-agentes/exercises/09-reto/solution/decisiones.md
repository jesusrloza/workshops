

## Decisiones (de la persona, tras revisar el plan)

- **Módulo propio, no `motor.ts`.** El límite no es una regla del juego: protege al servidor. Va en `src/limitador.ts`, puro y con su prueba. Lo añado a «Reglas» de `AGENTS.md`.
- **Cubeta de fichas en vez de ventana deslizante.** Hace lo mismo con dos números por conexión en vez de una lista de 20 marcas: `crearCubeta(porSegundo, ahora)` y `permitir(cubeta, ahora)`. Se recupera `porSegundo` fichas por segundo, hasta `porSegundo` como mucho.
- **Se acepta del plan:** el estado vive en la conexión (`ws.data`), sin nada que limpiar al cerrar; `performance.now()`; comprobar el límite antes de `JSON.parse`; los rechazados no cuentan; un ritmo sostenido de 20/s pasa entero. Las dos últimas, como pruebas del contrato.
- **Riesgo del `keyup` perdido: aceptado por ahora.** Una persona no llega a 20 teclas por segundo. Si se ve en partidas reales, el cliente reenviará la dirección (otra tarea).
- **Contrato:** `tests/limitador.test.ts`, escrito por mí antes de la implementación.
