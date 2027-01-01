Construye la pantalla «Cuenta del socio» de Bodega. Junta los tickets #4 (historial de préstamos de un socio) y #6 (pagar una multa y desbloquear al socio), de datos/tickets.md. La usa quien atiende el mostrador, a menudo en una computadora vieja o en el celular.

La maqueta es docs/maquetas/cuenta-socio.html: ábrela para ver el comportamiento. Es una guía, no código para copiar, y sus datos son inventados.

## Qué construir
Propuesta base: A, Cobrar primero. Una sola columna: nombre y si puede pedir prestado; la deuda total con un botón que la cobra entera; sus multas, cada una con «Cobrar solo esta»; lo que tiene ahora; y al final el historial, de 5 en adelante con «Ver más».

Piezas de las otras propuestas:
- Cada multa aparece en la fila del préstamo que la causó (de B).
- Al cobrar se escribe con cuánto paga y la pantalla calcula el cambio (de C).
- Al terminar el cobro, una pantalla dice cómo quedó el socio y qué le falta devolver (de C).

Opinión de cada propuesta:
- A, Cobrar primero: Me gusta.
- B, Libreta: Más o menos.
- C, Un paso a la vez: Más o menos.

## Decisiones de producto
- ¿Se puede pagar solo una parte de la deuda? Sí, pero multas completas: elige cuáles paga.
- ¿Quién puede registrar un pago? Cualquiera que atienda, y se anota quién cobró.
- ¿Cuándo se desbloquea el socio? Solo, cuando su deuda baja de $50.
- ¿Se desbloquea si aún tiene una herramienta vencida? Sí, con un aviso de lo que deberá al devolver.
- ¿Qué se guarda de cada pago? Fecha y monto.
- ¿Y si se cobra por error? Se confirma antes y no se deshace desde la página.
- ¿Se puede perdonar una multa? No por ahora; se decide en otro ticket.
- ¿Quién puede ver la cuenta de un socio? Solo quien atiende.
- ¿Qué hacemos con las multas negativas viejas? Esperar a que #11 esté resuelto antes de cobrar.
Si una decisión contradice a la maqueta, manda la decisión. La maqueta supone multas completas y desbloqueo automático por debajo de $50.

## Notas
La página es interna: solo se abre en la computadora del mostrador. Las claves de acceso van en un ticket aparte; mientras, quien cobra escribe su nombre.

## Contexto real
- public/index.html: la página actual, un solo archivo con HTML, CSS y JS sin framework ni dependencias. Usa system-ui, títulos en ui-serif/Georgia, fondo #faf9f7, texto #1c1917, líneas #d6d3d1 y texto tenue #78716c.
- src/servidor.ts: Bun.serve con GET /, GET /salud, GET /api/herramientas, POST /api/prestamos y POST /api/devoluciones. Un ErrorBodega responde 409 con {"error": "…"}. No hay rutas para listar socios, ver un historial ni pagar: hay que crearlas.
- src/bodega.ts: herramientas(), prestar() y devolver(). Préstamo de 7 días (DIAS_PRESTAMO) y máximo 2 a la vez (MAX_ACTIVOS).
- src/db.ts, tablas en SQLite:
  - herramientas (id, nombre, categoria)
  - socios (id, nombre, bloqueado 0/1)
  - prestamos (id, herramienta, socio, desde, vence, devuelto; devuelto es NULL mientras la tiene)
  - multas (id, socio, prestamo, monto, pagada 0/1). No guarda fecha de pago, quién cobró ni abonos.
  - abrir() solo hace CREATE TABLE IF NOT EXISTS: una columna nueva necesita una migración que conserve los datos de bodega.db.
- Las fechas son texto AAAA-MM-DD. BODEGA_HOY fija el día en las pruebas. Sin ella el día es UTC (ticket #12).

## Reglas de multas (src/multas.ts)
- 10 pesos por día de retraso, con tope de 100 por préstamo. A tiempo o antes: 0.
- La multa se crea al devolver. Una herramienta vencida que sigue fuera todavía no tiene multa: muéstralo como «si la devuelve hoy», nunca como deuda.
- devolver() bloquea al socio cuando sus multas sin pagar suman 50 o más. Hoy nada lo desbloquea.
- Puede haber multas negativas guardadas de antes del arreglo #3 (ticket #11). No las corrijas aquí.

## Reglas para cobrar
- El navegador manda qué se paga y el servidor calcula el monto: nunca confíes en un total que venga de la página.
- Marcar el pago y desbloquear van en una sola transacción.
- Repetir la misma petición no cobra ni registra dos veces, y no se puede pagar la multa de otro socio.
- Si no hay respuesta, la pantalla no dice que falló ni que se pagó: dice que no se sabe, pide no cobrar otra vez y deja reintentar sin riesgo.

## Calidad
- Vacío: un socio sin préstamos ni multas ve un texto claro, sin tablas vacías ni botones de cobrar.
- Cientos: con 340 préstamos carga rápido, no los pinta todos de golpe y se puede llegar al más viejo.
- Error: ningún fallo de red pierde lo que ya se había marcado ni deja un botón muerto.
- 360 px: sin desplazamiento horizontal, botones de al menos 44 px de alto y nombres largos con acentos completos, sin cortar.
- Claro y oscuro: sigue prefers-color-scheme. Contraste mínimo de 4.5:1 en texto y 3:1 en bordes de controles. Nada se distingue solo por el color. Ningún texto de menos de 11 px.
- Teclado: todo se alcanza con Tab, el foco se ve y no se pierde al repintar, y los resultados se anuncian con role="status".
- Los nombres se escriben con textContent, no con innerHTML.

## Para darlo por hecho
- Lee CLAUDE.md. Todo cambio en src/multas.ts, y toda lógica de pago o desbloqueo, lleva una prueba que falle sin el cambio.
- Prueba al menos: pagar y desbloquear, pagar y seguir bloqueado, pagar dos veces, pagar una multa ajena, socio desconocido y socio sin préstamos.
- bash scripts/check.sh en verde y la skill /verify con la app de verdad. No cambies scripts/check.sh ni tests/aceptacion/: si algo ahí te parece mal, para y dilo.

