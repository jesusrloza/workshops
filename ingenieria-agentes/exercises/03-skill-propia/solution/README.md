# Soluciones · 03

La skill completa: [`partida-de-prueba/SKILL.md`](partida-de-prueba/SKILL.md) y [`partida-de-prueba/scripts/partida.ts`](partida-de-prueba/scripts/partida.ts). En el juego van en `.claude/skills/partida-de-prueba/`, con el enlace `.agents/skills → ../.claude/skills`.

**1.** Depende de la máquina. En la del autor, con 20 jugadores el p99 es ~52 ms y con 300, 169 ms; el corte está entre los dos. Lo que se evalúa es el método: si el agente da un número tras una sola medida, la regla de «Cómo leer el resultado» no basta. Se puede reforzar en la skill («repite cada medida tres veces y da la mediana») o, mejor, hacerlo en el script con una opción `--repeticiones`.

**2.** Una skill `limpiar-lab` en `.claude/skills/limpiar-lab/SKILL.md` con, en el frontmatter, `disable-model-invocation: true`. Con ese campo, Claude Code no la carga por su cuenta: solo con `/limpiar-lab`. Es un campo propio de Claude Code, no del estándar: en otros harnesses puede dar error, así que esa skill no conviene enlazarla en `.agents/skills`.

**3.** Una versión en [`verify/SKILL.md`](verify/SKILL.md). Reutiliza el script de `partida-de-prueba` para la parte que se repite igual (arrancar, conectar, medir) y deja al modelo lo que necesita criterio: qué probar según el cambio y qué debería fallar. Pide la salida real de cada paso: sin ella, «lo he verificado» es solo una frase.

**4.** Mediciones reales con el trabajo lento al principio de `avanzar()`:

| Trabajo en cada avance | p50 | p99 | Fotos en 5 s | ¿Pasa? |
|---|---|---|---|---|
| Ninguno | 50,5 ms | 51,5 ms | 98 | Sí |
| Ordenar 100 000 números | 50,3 ms | 55,3 ms | 98 | Sí |
| Ordenar 600 000 números | 119,9 ms | 251,5 ms | 35 | No (`rc=1`) |

Con 100 000 números casi no se nota: el avance tarda unos milisegundos más, pero todavía cabe en sus 50 ms y `setInterval` saca las fotos a su hora. Con 600 000 ya no cabe y todo se retrasa de golpe. El intervalo entre fotos es una medida **tardía**: avisa cuando el margen ya se acabó. Para verlo antes hay que medir **dentro** del servidor cuánto tarda cada avance (por ejemplo, `performance.now()` antes y después de `avanzar()` y publicarlo en `/salud`) y que la skill compare ese tiempo con el presupuesto de 50 ms.
