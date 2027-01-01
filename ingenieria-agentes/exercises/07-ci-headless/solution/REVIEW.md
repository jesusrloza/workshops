# Instrucciones de revisión

Fallar, en este juego, es que un jugador pueda hacer trampa o tirar el servidor. Eso siempre es Importante.

- Cada afirmación sobre el comportamiento lleva un archivo y una línea como prueba.
- Si un fallo es parte de un patrón, dilo, para que se arreglen todos los casos.
- Si cambia `src/servidor.ts`, mira qué pasa con un cliente que manda basura o mensajes de más.
- Sáltate `bun.lock` y lo que ya comprueba `scripts/ci.sh`.
- Estilo y nombres son un Nit. Cinco como mucho.
