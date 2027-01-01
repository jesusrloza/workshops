---
name: verify
description: Comprueba un cambio en Luciérnagas usándolo de verdad, como lo haría una persona, no solo con las pruebas. Úsala antes de cada commit que cambie src/ o public/.
---

# Verificar un cambio

Las pruebas dicen que el motor hace lo que dice el contrato. Esto comprueba que el juego sigue funcionando entero.

1. `bun test` y el build de «Verificar» en `AGENTS.md`: tienen que salir con 0.
2. Una partida corta, con servidor y jugadores falsos de verdad:

   ```bash
   bun .claude/skills/partida-de-prueba/scripts/partida.ts --jugadores 4 --segundos 2
   ```

   Sale con 0 si el servidor envió las fotos a su hora.
3. Prueba la parte que cambió, de fuera hacia dentro: si cambió una regla, busca la prueba que la cubre y léela; si cambió el servidor, conecta un cliente y mándale algo que **deba fallar** (un mensaje que no es JSON, una dirección fuera de rango) y comprueba que el servidor lo rechaza y sigue en pie.
4. En la respuesta, enseña la salida real de cada paso. Si un paso no se pudo hacer, dilo.

Solo datos de prueba: nunca toques `.env` ni partidas de otra persona.
