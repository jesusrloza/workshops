# Bodega

- Para dar algo por hecho: `bash scripts/check.sh` (pruebas y la app de verdad, con base en memoria).
- `src/multas.ts` mueve dinero y bloquea socios: un cambio ahí lleva una prueba que falle sin el cambio, porque un error ahí cobra de más a una persona real.
- Las fechas entran como texto `AAAA-MM-DD`: el servidor acepta `BODEGA_HOY` para fijar el día en las pruebas.
- Si `scripts/check.sh` te parece mal, para y dilo: no lo cambies tú, porque decide qué pasa.
