#!/usr/bin/env bash
# Hook Stop: el agente no da la tarea por terminada si scripts/ci.sh falla.
# Exit 2 = el check falló y el agente vuelve al trabajo; exit 1 sería «el hook está roto».
cd "$CLAUDE_PROJECT_DIR" || exit 2

# Tres intentos por sesión, para que un check imposible no lo deje dando vueltas.
sesion=$(jq -r '.session_id // "sin-sesion"')
cuenta="${TMPDIR:-/tmp}/al-terminar-$sesion"
n=$(( $(cat "$cuenta" 2>/dev/null || echo 0) + 1 ))

if bash scripts/ci.sh >&2; then
  rm -f "$cuenta"
  exit 0
fi
if [ "$n" -gt 3 ]; then
  echo "scripts/ci.sh sigue fallando tras 3 intentos: lo dejo pasar, revísalo tú." >&2
  rm -f "$cuenta"
  exit 0
fi
echo "$n" > "$cuenta"
echo "scripts/ci.sh falla (intento $n de 3): arréglalo antes de terminar." >&2
exit 2
