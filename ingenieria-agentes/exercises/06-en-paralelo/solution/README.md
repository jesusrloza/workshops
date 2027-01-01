# Soluciones · 06

El final del ejercicio: `tests/limite.test.ts` y `tests/ronda.test.ts`, cada uno en su commit de contrato; las implementaciones de [`limite/`](limite/) y [`ronda/`](ronda/) en sus ramas; un merge en `main` con 13 pruebas en verde, y ni worktrees ni ramas de sobra.

**1.** Las dos ramas cambian la misma línea de `/salud`, así que git no puede elegir:

```text
CONFLICT (content): Merge conflict in src/servidor.ts
Automatic merge failed; fix conflicts and then commit the result.
```

Una resolución que hace las dos cosas:

```ts
if (url.pathname === "/salud") {
  const primero = [...partida.jugadores.values()].sort((a, b) => b.puntos - a.puntos)[0];
  return Response.json({ ok: true, jugadores: partida.jugadores.size, luces: partida.luces.length, primero: primero?.nombre ?? null });
}
```

Luego `git add src/servidor.ts`, `bun test` y `git commit --no-edit`. Si se lo pides al agente, revisa el resultado con `git diff HEAD~1`: resolver un conflicto es fácil de hacer mal sin que falle ninguna prueba (aquí `/salud` no tiene pruebas).

**2.** No hay una cifra: depende de lo grandes que sean las tareas y de lo claros que sean los contratos. Lo que se nota enseguida es que el agente termina antes de que tú acabes de revisar la rama anterior. Más agentes solo rinden si revisas menos: contratos que digan «terminado» por ti y un check en CI (07).

**3.** Un esqueleto (los nombres de los agentes salen de `herdr agent list`):

```bash
herdr agent prompt "$LIMITE" "$(cat encargo-limite.txt)" --wait --until done &
herdr agent prompt "$RONDA" "$(cat encargo-ronda.txt)" --wait --until done &
wait
for w in ../luciernagas-limite ../luciernagas-ronda; do (cd "$w" && bun test) || echo "✘ $w"; done
```

Te falta lo mismo que en una revisión de verdad: saber que el agente no tocó `tests/` (el hook del 04 ayuda, pero no es un muro) y que «verde» lo dice algo que no controla el agente. Eso es el CI del 07.
