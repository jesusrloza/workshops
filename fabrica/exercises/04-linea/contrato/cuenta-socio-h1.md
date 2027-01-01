# Cuenta del socio, hito 1: ver si puede llevarse algo y cuánto debe

Parte de #4 y #6. Diseño y firmas en `docs/planes/cuenta-socio.html` (hito 1); decisiones de pantalla en `docs/maquetas/decisiones.md`.

## Resuelto significa

1. `cuenta(db, socio, hoy)` en `src/bodega.ts` devuelve el tipo `Cuenta` del plan: veredicto (`si`, `bloqueado` o `tope`), deuda, límite, multas pendientes y lo que tiene ahora.
2. La deuda solo suma multas sin pagar. Una herramienta vencida que sigue fuera dice cuánto sería la multa si la devuelve hoy, y no cuenta como deuda.
3. Un socio sin préstamos tiene la cuenta vacía; uno que no existe da `ErrorBodega("socio desconocido")`, que la API responde con 409.
4. `GET /api/socios`, `GET /api/socios/:id` y `GET /cuenta?socio=N` (página nueva, `public/cuenta.html`) funcionan.
5. La página dice «No puede llevarse herramientas» a un socio bloqueado, muestra «Si la devuelve hoy» en lo vencido y no se desborda en 360 px.
6. El servidor escucha solo en `127.0.0.1`. Esto no lo mide una prueba: va en la evidencia del PR.
7. `bash scripts/check.sh` en verde, y `tests/aceptacion/` sin cambios.

## Fuera

- Cobrar: no hay botones de cobrar (hito 3, espera al #11).
- El historial completo (hito 2).
- Cambiar `src/multas.ts`.
