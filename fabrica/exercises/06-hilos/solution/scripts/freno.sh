#!/usr/bin/env bash
# Freno de Bodega: hook Stop. Si check.sh no está en verde, el agente no termina:
# vuelve a trabajar con el motivo (exit 2). Como máximo 3 vueltas por sesión; a la cuarta, para y avisa.
cd "$(dirname "$0")/.."
sesion=$(jq -r .session_id)
# En un worktree, .git es un archivo: el contador va en la carpeta git de cada worktree.
cuenta="$(git rev-parse --git-dir)/freno-$sesion"
salida=$(bash scripts/check.sh 2>&1)
if [ $? -eq 0 ]; then rm -f "$cuenta"; exit 0; fi
n=$(( $(cat "$cuenta" 2>/dev/null || echo 0) + 1 ))
echo $n > "$cuenta"
if [ $n -gt 3 ]; then
  echo "freno: 3 vueltas sin verde; la línea se detiene y lo revisa una persona" >&2
  exit 0
fi
{ echo "freno (vuelta $n de 3): scripts/check.sh no está en verde. No termines todavía:"; echo "$salida" | tail -n 25; } >&2
exit 2
