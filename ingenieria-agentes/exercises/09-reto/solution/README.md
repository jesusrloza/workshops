# Soluciones · 09

El final del ejercicio, en `main`: `docs/planes/limitador.md` (el plan del agente más [`decisiones.md`](decisiones.md)) y la regla nueva de `AGENTS.md` en el commit «Plan»; [`limitador.test.ts`](limitador.test.ts) en el commit «Contrato»; [`src/limitador.ts`](src/limitador.ts) y el cambio de [`src/servidor.ts`](src/servidor.ts) en la rama `limitador`, unida con un merge.

**1.** El cambio del cliente es una línea (el `setInterval` de la pista). La prueba nueva va en `tests/limitador.test.ts`, en un commit propio:

```ts
test("10 mensajes por segundo durante un minuto pasan todos", () => {
  const c = crearCubeta(20, 0);
  for (let t = 0; t < 60_000; t += 100) expect(permitir(c, t)).toBe(true);
});
```

Pasa sin tocar el limitador: el reto no pide código nuevo en el servidor, sino comprobar que el cambio del cliente cabe en el límite. Es una prueba de que dos decisiones (20/s en el servidor, 10/s en el cliente) son compatibles, y avisa si alguien baja el límite.

**2.** Depende de la función que elijas. Lo que se suele ver: el plan de Haiku es más corto y más literal (sigue `AGENTS.md` al pie de la letra, como hizo aquí Sonnet con `motor.ts`), y en la implementación da más vueltas, pero con un contrato claro llega. Donde más se nota el modelo es en los riesgos del plan: el del `keyup` perdido exige leer el cliente sin que nadie lo pida.

**3.** Un esqueleto de `SKILL.md`:

```markdown
---
name: funcion-nueva
description: Lleva una función nueva del juego de punta a punta (plan, contrato, implementación en worktree, CI y merge). Úsala cuando pidan una función nueva, no para arreglos pequeños.
---

1. Plan en `docs/planes/<funcion>.md`: archivos, funciones, pruebas y riesgos. **Para y pide a la persona sus decisiones.**
2. Propón las pruebas del contrato en el chat, sin escribirlas en `tests/`. **Para: las escribe y sube la persona.**
3. `git worktree add ../luciernagas-<funcion> -b <funcion>`, implementa y ejecuta `bash scripts/ci.sh`.
4. Enseña `git diff --stat` y espera el visto bueno antes del commit y del merge.
```

La skill es una petición; el agente puede saltarse un «para». Lo que lo impide: el hook del 04 bloquea que escriba en `tests/` (así el contrato solo puede ponerlo la persona), y `ci.sh` rechaza un commit que mezcle pruebas y código. Para que tampoco pueda hacer el merge, añade `Bash(git merge *)` a `deny` en `.claude/settings.json`.
