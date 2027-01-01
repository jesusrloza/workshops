# Soluciones · 04

El final del ejercicio: [`hooks/proteger-tests.ts`](hooks/proteger-tests.ts) en `.claude/hooks/` y [`settings.json`](settings.json) en `.claude/`, en un commit.

**1.** `cat tests/a 1> tests/b` pasa (`rc=0`): la regla no cuenta `1>` como escritura. Hay muchos más (`perl -pi`, `python3 -c`, `bun -e` con `Bun.write`). No merece la pena perseguirlos todos: el hook es un badén para el error típico, y la garantía es el check del 02 en CI (07), que mira el resultado.

**2.** En `.claude/settings.json`, junto a `PreToolUse`:

```json
"Stop": [
  { "hooks": [ { "type": "command", "command": "cd \"$CLAUDE_PROJECT_DIR\" && bun test 1>&2 || exit 2" } ] }
]
```

Si las pruebas fallan, el agente recibe la salida de `bun test` y sigue trabajando en lugar de terminar. Sin probar con el modelo en este repo: se apoya en la [documentación de hooks](https://code.claude.com/docs/en/hooks).

**3.** Lo portable es el script (recibe JSON y devuelve un código) y la idea; el registro (`settings.json`, `matcher`, `$CLAUDE_PROJECT_DIR`) y los permisos son propios de Claude Code. Codex CLI y OpenCode tienen sus propios mecanismos de permisos y de extensiones, con otro formato.
