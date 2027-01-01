---
name: partida-de-prueba
description: Mide si el servidor de Luciérnagas aguanta carga. Arranca el servidor en un puerto libre, conecta jugadores falsos, juega unos segundos y mide el intervalo entre fotos (p50, p99 y máximo). Úsala cuando pregunten si el servidor aguanta N jugadores, si un cambio lo hizo más lento, o antes de dar por terminado un cambio en src/servidor.ts o en avanzar().
---

# Partida de prueba

El servidor envía una foto del prado cada 50 ms. Si el bucle se retrasa (CPU saturada, pausas, trabajo de más en cada avance), las fotos llegan tarde y el juego da tirones. Esta skill lo mide.

## Cómo

Desde la raíz del juego:

```bash
bun .claude/skills/partida-de-prueba/scripts/partida.ts --jugadores 20 --segundos 5
```

| Opción | Por defecto | Qué hace |
|---|---|---|
| `--jugadores N` | 20 | Jugadores falsos conectados a la vez |
| `--segundos S` | 5 | Duración de la partida |
| `--umbral MS` | 75 | p99 máximo aceptable del intervalo entre fotos |
| `--json` | no | Una línea JSON en lugar del resumen |

Sale con 0 si el p99 está dentro del umbral, con 1 si no, y con 2 si los argumentos están mal.

## Cómo leer el resultado

- **p50 ≈ 50 ms** es lo normal: una foto por avance.
- **p99 por encima del umbral o máximo por encima de 100 ms:** el bucle se retrasa. Se nota en pantalla.
- **Una sola medida no dice nada.** Para comparar, mide antes y después del cambio con los mismos parámetros, dos o tres veces cada uno.
- **Con cientos de jugadores, el medidor también trabaja:** los bots corren en la misma máquina que el servidor y cada uno decodifica todas las fotos. Si el p99 sube, repite con menos jugadores y más segundos antes de culpar al servidor.

## Informe

Responde con una tabla (jugadores, segundos, p50, p99, máximo, pasa o falla) y una frase de conclusión. No cambies código para mejorar la medida sin que te lo pidan.
