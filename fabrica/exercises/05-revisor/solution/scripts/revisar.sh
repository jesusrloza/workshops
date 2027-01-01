#!/usr/bin/env bash
# Revisión con contexto nuevo: un agente que no escribió el cambio lo revisa con REVIEW.md, sin poder editar.
# Si algo bloquea, el autor lo arregla en otra sesión y se revisa otra vez. Como mucho 3 rondas; después, una persona.
cd "$(dirname "$0")/.."
base=${1:-main}; rama=$(git branch --show-current)
mkdir -p docs/pr
for ronda in 1 2 3; do
  out=docs/pr/$rama-revision-$ronda.md
  claude -p "$(cat REVIEW.md)

Revisa la rama $rama contra $base (git diff $base...HEAD)." \
    --disallowedTools Edit Write NotebookEdit --permission-mode auto --output-format json > .git/revisor.json
  jq -r .result .git/revisor.json > "$out"
  bloquea=$(grep -c '^- \*\*bloquea' "$out")
  echo "ronda $ronda: revisor $(jq -r '"\(.total_cost_usd*100|round/100) USD, \(.num_turns) turnos"' .git/revisor.json); bloquean: $bloquea"
  if [ "$bloquea" -eq 0 ]; then echo "revisión: sin bloqueos en la ronda $ronda ($out)"; exit 0; fi
  [ $ronda -eq 3 ] && break
  claude -p "Un revisor encontró esto en tu rama ($out). Arregla lo que bloquea, o explica en $out por qué no, y haz el commit.

$(cat "$out")" --permission-mode auto --output-format json > .git/autor.json
  echo "         autor $(jq -r '"\(.total_cost_usd*100|round/100) USD, \(.num_turns) turnos"' .git/autor.json)"
done
echo "revisión: 3 rondas y sigue bloqueado; lo decide una persona"
exit 1
