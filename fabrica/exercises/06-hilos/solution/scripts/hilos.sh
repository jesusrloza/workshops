#!/usr/bin/env bash
# Lanza hasta 3 hilos a la vez: uno por ticket, cada uno en su worktree, su rama y su sesión.
# Uso: bash scripts/hilos.sh docs/hilos.json [--dry-run]
set -uo pipefail
cd "$(dirname "$0")/.."
plan=$1
n=$(jq '.hilos | length' "$plan") || exit 1
[ "$n" -ge 1 ] && [ "$n" -le 3 ] || { echo "hilos: tienen que ser entre 1 y 3 (hay $n)"; exit 1; }
repetidos=$(jq -r '[.hilos[].archivos[]] | group_by(.) | map(select(length > 1)[0]) | join(", ")' "$plan")
[ -z "$repetidos" ] || { echo "hilos: estos archivos están en más de un hilo: $repetidos"; exit 1; }
if jq -e '[.hilos[].archivos[]] | index("src/multas.ts")' "$plan" >/dev/null && [ "$n" -gt 1 ]; then
  echo "hilos: src/multas.ts mueve dinero y va solo"; exit 1
fi
if [ "${2:-}" = --dry-run ]; then jq -r '.hilos[] | "\(.rama): \(.archivos | join(", "))"' "$plan"; exit 0; fi

mkdir -p ../hilos
trap 'kill $(jobs -p) 2>/dev/null' INT TERM   # si paras hilos.sh, paras sus hilos
for rama in $(jq -r '.hilos[].rama' "$plan"); do
  git worktree add -q "../hilos/$rama" -b "$rama" main || exit 1
  pedido=$(jq -r --arg r "$rama" '.hilos[] | select(.rama == $r) |
    "Resuelve el ticket #\(.ticket): \(.titulo) (datos/tickets.md). Estás en la rama \(.rama), en tu propio worktree; otros hilos trabajan a la vez en otras ramas. Toca solo estos archivos: \(.archivos | join(", ")). Si necesitas otro, no lo toques: para y explícalo en el PR. Haz el commit en esta rama, con la descripción del PR en docs/pr/\(.rama).md: qué cambió, la salida real de bash scripts/check.sh y lo que no cubre."' "$plan")
  (cd "../hilos/$rama" && claude -p "$pedido" --permission-mode auto --output-format json > "../$rama.json" 2> "../$rama.err") &
done
wait

# El parte: lo que costó cada hilo, si su check está en verde y si se salió de su carril.
for rama in $(jq -r '.hilos[].rama' "$plan"); do
  costo=$(jq -r '"\(.total_cost_usd * 100 | round / 100) USD, \(.num_turns) turnos"' "../hilos/$rama.json" 2>/dev/null || echo "sin resultado")
  check=$(cd "../hilos/$rama" && bash scripts/check.sh | tail -n 1)
  fuera=$(comm -23 <(git diff --name-only "main...$rama" | grep -vx "docs/pr/$rama.md" | sort) \
                   <(jq -r --arg r "$rama" '.hilos[] | select(.rama == $r) | .archivos[]' "$plan" | sort) | paste -sd, -)
  echo "$rama · $costo · $check · fuera del carril: ${fuera:-nada}"
done
