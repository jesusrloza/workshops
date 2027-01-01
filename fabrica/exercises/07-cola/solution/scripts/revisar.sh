#!/usr/bin/env bash
# Revisión con contexto nuevo: un agente que no escribió el cambio lo revisa con REVIEW.md, sin poder editar.
# Si algo bloquea, el autor lo arregla en otra sesión y se revisa otra vez. Como mucho 3 rondas; después, una persona.
cd "$(dirname "$0")/.."
base=${1:-main}; rama=$(git branch --show-current)
dir=$(git rev-parse --git-dir)   # en un worktree, .git es un archivo
mkdir -p docs/pr
for ronda in 1 2 3; do
  out=docs/pr/$rama-revision-$ronda.md
  claude -p "$(cat REVIEW.md)

Revisa la rama $rama contra $base (git diff $base...HEAD)." \
    --disallowedTools Edit Write NotebookEdit --permission-mode auto --output-format json > "$dir/revisor.json"
  # Sin respuesta del revisor no hay revisión: un archivo vacío no es «sin bloqueos».
  jq -re 'select(.is_error | not) | .result' "$dir/revisor.json" > "$out" || { rm -f "$out"; echo "revisión: el revisor no respondió; no cuenta como revisada"; exit 1; }
  bloquea=$(grep -c '^- \*\*bloquea' "$out")
  echo "ronda $ronda: revisor $(jq -r '"\(.total_cost_usd*100|round/100) USD, \(.num_turns) turnos"' "$dir/revisor.json"); bloquean: $bloquea"
  if [ "$bloquea" -eq 0 ]; then echo "revisión: sin bloqueos en la ronda $ronda ($out)"; exit 0; fi
  [ $ronda -eq 3 ] && break
  claude -p "Un revisor encontró esto en tu rama ($out). Arregla lo que bloquea, o explica en $out por qué no, y haz el commit.

$(cat "$out")" --permission-mode auto --output-format json > "$dir/autor.json"
  echo "         autor $(jq -r '"\(.total_cost_usd*100|round/100) USD, \(.num_turns) turnos"' "$dir/autor.json")"
done
echo "revisión: 3 rondas y sigue bloqueado; lo decide una persona"
exit 1
