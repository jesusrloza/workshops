#!/usr/bin/env bash
# Lo que envejece y el siguiente agente se cree: archivos .md que nadie pidió y comentarios de más.
# Falla si la rama trae un .md nuevo fuera de specs/ y docs/, o un archivo de src/ o public/ con 20 o más
# líneas nuevas en el que más de 1 de cada 4 es comentario. Se mide por archivo: en todo el diff se diluye.
cd "$(dirname "$0")/.."
base=$(git merge-base main HEAD 2>/dev/null) || exit 0
fallos=0
sueltos=$( { git diff --name-only --diff-filter=A "$base" -- '*.md'; git ls-files --others --exclude-standard -- '*.md'; } |
  grep -vE '^(specs|docs)/|^\.claude/|^(README|CLAUDE|REVIEW)\.md$' | sort -u)
if [ -n "$sueltos" ]; then echo "markdown que nadie pidió (va en specs/ o docs/, o no va):"; echo "$sueltos"; fallos=1; fi
# El diff, más los archivos nuevos que aún no están en git (el diff no los ve).
{ git diff "$base" -- src public
  git ls-files --others --exclude-standard -- src public | while read -r f; do echo "diff --git a/$f b/$f"; sed 's/^/+/' "$f"; done
} | awk '
  /^diff --git/ { f = $NF; sub(/^b\//, "", f); next }
  /^\+\+\+/ { next }
  /^\+/ { l = substr($0, 2); if (l ~ /^[ \t]*$/) next; t[f]++; if (l ~ /^[ \t]*(\/\/|\/\*|\*|<!--)/) c[f]++ }
  END {
    for (f in t) { tot += t[f]; com += c[f]
      if (t[f] >= 20 && c[f] * 4 > t[f]) { print "comentarios de más en " f ": " c[f] " de " t[f] " líneas nuevas; deja solo el porqué"; mal = 1 } }
    if (!mal) print "pasivo: " com + 0 " comentarios en " tot + 0 " líneas nuevas, sin archivos que se pasen"
    exit mal }' || fallos=1
exit $fallos
