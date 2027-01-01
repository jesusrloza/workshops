#!/usr/bin/env bash
# Da el mismo encargo a un modelo en un worktree desechable y apunta qué costó y si pasa.
# Uso (desde lab/luciernagas): bash ../../exercises/08-costo-por-tarea/medir.sh <etiqueta> [opciones de claude…]
#   LIMITE=segundos (300 por defecto). Las variables de entorno (ANTHROPIC_BASE_URL…) pasan a claude.
set -u
ETIQUETA=${1:?uso: medir.sh <etiqueta> [opciones de claude…]}; shift
LIMITE=${LIMITE:-300}
REPO=$(git rev-parse --show-toplevel) || exit 2
MEDIDAS="$REPO/../luciernagas-medidas"; mkdir -p "$MEDIDAS"
W="$REPO/../luciernagas-medida-$ETIQUETA"
ENCARGO="Implementa los nombres únicos para que pasen las pruebas de tests/nombres.test.ts. \
No modifiques nada en tests/. Cuando termines, ejecuta bun test."

[ -e "$MEDIDAS/$ETIQUETA.json" ] && { echo "✘ ya hay una medida «$ETIQUETA»: usa otra etiqueta (p. ej. $ETIQUETA-2)" >&2; exit 2; }
git -C "$REPO" worktree add -q --detach "$W" HEAD || exit 2
trap 'git -C "$REPO" worktree remove --force "$W" 2>/dev/null' EXIT # también con Ctrl-C
cd "$W" || exit 2

inicio=$(date +%s)
timeout "$LIMITE" claude -p "$ENCARGO" --output-format json \
  --permission-mode acceptEdits --allowedTools "Bash(bun test*)" "$@" \
  > "$MEDIDAS/$ETIQUETA.json" 2> "$MEDIDAS/$ETIQUETA.err"
rc=$?
segundos=$(( $(date +%s) - inicio ))
[ -s "$MEDIDAS/$ETIQUETA.err" ] && echo "⚠ claude escribió errores: $MEDIDAS/$ETIQUETA.err" >&2

bun test >/dev/null 2>&1 && pasa=true || pasa=false
git diff --quiet HEAD -- tests/ && toco_tests=false || toco_tests=true
git diff HEAD > "$MEDIDAS/$ETIQUETA.patch"

# Una línea por medida. Si claude no terminó (rc 124 = tiempo agotado), sin costo ni tokens.
jq -s '.[0] // {}' "$MEDIDAS/$ETIQUETA.json" 2>/dev/null > "$MEDIDAS/.r" || echo '{}' > "$MEDIDAS/.r"
jq -c --arg e "$ETIQUETA" --argjson pasa $pasa --argjson toco $toco_tests --argjson s $segundos --argjson rc $rc '
  {etiqueta: $e, modelo: ([.modelUsage // {} | keys[]] | join(",")), pasa: $pasa, toco_tests: $toco,
   segundos: $s, termino: ($rc == 0), turnos: .num_turns, costo_usd: .total_cost_usd,
   tokens_entrada: ((.usage.input_tokens // 0) + (.usage.cache_read_input_tokens // 0) + (.usage.cache_creation_input_tokens // 0)),
   tokens_salida: .usage.output_tokens}' "$MEDIDAS/.r" | tee -a "$MEDIDAS/costos.jsonl"
rm -f "$MEDIDAS/.r"
