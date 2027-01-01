#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/bodega
if pre_mode; then
  title "07 · Antes de empezar"
  check "el 06 está hecho (las ramas de docs/hilos.json, unidas en main)" "haz el 06: bash exercises/06-hilos/check.sh" \
    bash -c "r=\$(git -C $LAB show main:docs/hilos.json 2>/dev/null | jq -r '.hilos[].rama'); [ -n \"\$r\" ] && for x in \$r; do git -C $LAB merge-base --is-ancestor \$x main || exit 1; done"
  check "claude está instalado (u otro agente)" "ver docs.claude.com/claude-code" command -v claude
  check "bun y jq están instalados" "instala bun y jq" bash -c "command -v bun && command -v jq"
  pre_done
fi

# Un clon de main en un directorio temporal; ejecuta $1 dentro y lo borra. La cola del clon empieza vacía.
en_clon() {
  local d r; d=$(mktemp -d) || return 1
  git clone -q "$LAB" "$d/b" && (cd "$d/b" && git config user.name x && git config user.email x@x && eval "$1"); r=$?; rm -rf "$d"; return $r
}
tareas() { git -C "$LAB" show main:docs/cola.json 2>/dev/null | jq -r ".tareas[].$1"; }
FN="$(declare -f en_clon tareas); LAB=$LAB"
# Un claude que falla: el revisor no responde, dentro de un worktree.
MUDO='[ -f scripts/revisar.sh ] && mkdir ../bin && printf "#!/bin/sh\nexit 1\n" > ../bin/claude && chmod +x ../bin/claude && git worktree add -q ../w -b w && cd ../w && ! PATH=$PWD/../bin:$PATH bash scripts/revisar.sh >/dev/null 2>&1'
# Cinco tareas inventadas: 1 y 2 comparten archivo, 3 y 4 son libres y 5 no cabe.
CINCO='jq -n "{tareas: [[1,\"a\"],[2,\"a\"],[3,\"b\"],[4,\"c\"],[5,\"d\"]] | map({ticket: .[0], titulo: \"x\", rama: \"cola-\(.[0])-x\", archivos: [.[1]], criterios: [\"x\"], espera: []})}" > docs/cola.json && git add docs && git commit -qm x && [ "$(bun scripts/cola.ts --dry-run | grep entra | cut -d" " -f1 | paste -sd" ")" = "#1 #3 #4" ]'
FILAS='const {Database} = require("bun:sqlite"); const t = new Database(process.argv[1], {readonly: true}).query("SELECT * FROM tareas").all(); const q = process.argv.slice(2).map(Number); process.exit(q.length && q.every((n) => t.some((f) => f.ticket === n && f.estado === "hecha" && f.costo > 0 && f.rondas > 0 && f.verde === 1)) ? 0 : 1)'
tablero() {
  local log p r=1; log=$(mktemp)
  (cd "$LAB" && PORT=0 exec bun scripts/tablero.ts) > "$log" 2>&1 & p=$!
  for _ in $(seq 50); do grep -q localhost: "$log" && break; sleep 0.1; done
  local url; url=$(grep -o 'localhost:[0-9]*' "$log")
  [ -n "$url" ] && curl -sf "$url/" | grep -q 'Tablero de Bodega' &&
    [ "$(curl -sf "$url/api/tablero" | jq -r '.tareas[].ticket')" = "$(tareas ticket)" ] && [ -n "$(tareas ticket)" ] && r=0
  kill $p; rm -f "$log"; return $r
}

title "07 · La cola y el tablero"
check "el revisor falla si no hay respuesta, también en un worktree" "paso 1: revisar.sh con git rev-parse --git-dir y jq -e" bash -c "$FN; en_clon '$MUDO'"
check "las reglas de la cola tienen pruebas y pasan" "paso 2: scripts/cola.ts y scripts/cola.test.ts" bash -c "$FN; en_clon 'bun test scripts/cola.test.ts'"
check "con 5 tareas inventadas, --dry-run deja entrar a la 1, la 3 y la 4" "paso 2: scripts/cola.ts" bash -c "$FN; en_clon '$CINCO'"
check "la cola está firmada en main (docs/cola.json) y no se atasca" "paso 4: docs/cola.json en un commit de main" \
  bash -c "$FN; [ -n \"\$(tareas ticket)\" ] && en_clon 'bun scripts/cola.ts --dry-run'"
check "cada tarea trae su PR y su revisión" "paso 5: bun scripts/cola.ts" \
  bash -c "$FN; [ -n \"\$(tareas rama)\" ] || exit 1; for x in \$(tareas rama); do git -C $LAB show \$x:docs/pr/\$x.md >/dev/null && git -C $LAB show \$x:docs/pr/\$x-revision-1.md | grep -q . || exit 1; done"
check "todas están hechas en la tabla, con su costo, sus rondas y el check en verde" "paso 6: bun scripts/cola.ts firmar <ticket>" \
  bash -c "$FN; bun -e '$FILAS' $LAB/.git/cola.db \$(tareas ticket)"
check "y unidas en main, que sigue en verde" "paso 6: bun scripts/cola.ts firmar <ticket>" \
  bash -c "$FN; [ -n \"\$(tareas rama)\" ] || exit 1; for x in \$(tareas rama); do git -C $LAB merge-base --is-ancestor \$x main || exit 1; done; en_clon 'bash scripts/check.sh'"
check "el tablero enseña las tareas de la cola" "paso 5: bun scripts/tablero.ts" tablero
summary
