# 05 · Solución

Las dos páginas que produjo `claude -p` en la prueba del taller (21-12-2026), sin retocar:

- [`animacion.html`](animacion.html): la luz que se apaga, el «+1» que sube y el marcador que cuenta; tres easings, tres duraciones, la línea de tiempo y el CSS final. Al final, lo que habría que resolver para llevarla al juego (el canvas, el marcador que se reescribe en cada mensaje). 0.58 USD, 12 turnos, 2 min.
- [`prototipo.html`](prototipo.html): la pantalla para entrar, con nombre, ocho colores y vista previa; 7 decisiones, 5 cosas fuera y 5 preguntas. Descubrió que el ticket #13 («cliente») también necesita cambiar el servidor. 0.89 USD, 26 turnos, 3 min.

**Retos.** 1: `con movimiento reducido: {… 'mueven': N}` con N mayor que 0. 2: depende de la respuesta; lo importante es que el prompt cite las decisiones. 3: `document.activeElement` tras cada `Tab` simulado con Chrome sin pantalla.
