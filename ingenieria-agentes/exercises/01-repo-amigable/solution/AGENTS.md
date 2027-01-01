# Luciérnagas

Juego multijugador para el navegador. El servidor (Bun + TypeScript) manda: recibe la dirección de cada jugador por WebSocket y envía el estado a todos 20 veces por segundo.

## Verificar

Ejecuta esto antes de dar una tarea por terminada. Todo debe salir con 0:

```bash
bun test
bun build src/servidor.ts --target=bun --outdir=/tmp/luciernagas-build
```

Para jugar: `bun run start` y abre http://localhost:4321 (varias pestañas = varios jugadores).

## Reglas

- No modifiques ni borres nada en `tests/` salvo que la tarea lo pida, porque las pruebas son el contrato que dice si una tarea está hecha. Si una prueba falla, arregla el código.
- Toda regla nueva del juego va en `src/motor.ts`, con su prueba, porque el motor no tiene red ni reloj y es lo único que se prueba sin arrancar el servidor.
- Sin dependencias nuevas sin preguntar: cada una es código de otros que entra en el juego sin revisión.
- El cliente nunca decide puntos ni posiciones, solo envía hacia dónde quiere ir, porque cualquiera puede falsear lo que manda un navegador.
