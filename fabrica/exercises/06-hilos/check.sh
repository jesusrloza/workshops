#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/bodega
if pre_mode; then
  title "06 · Antes de empezar"
  check "el 05 está hecho (REVIEW.md en main y la rama hito-1-cuenta)" "haz el 05: bash exercises/05-revisor/check.sh" \
    bash -c "git -C $LAB show main:REVIEW.md >/dev/null 2>&1 && git -C $LAB rev-parse -q --verify hito-1-cuenta >/dev/null"
  check "claude está instalado (u otro agente)" "ver docs.claude.com/claude-code" command -v claude
  check "jq está instalado" "instala jq" command -v jq
  pre_done
fi

# Un clon de main en un directorio temporal; ejecuta $1 dentro y lo borra.
en_clon() {
  local d r; d=$(mktemp -d) || return 1
  git clone -q "$LAB" "$d/b" && (cd "$d/b" && eval "$1"); r=$?; rm -rf "$d"; return $r
}
# Las ramas del plan que está en main.
ramas() { git -C "$LAB" show main:docs/hilos.json 2>/dev/null | jq -r '.hilos[].rama'; }
FN="$(declare -f en_clon ramas); LAB=$LAB"
FRENO='git worktree add -q ../w -b w && cd ../w && touch NOTAS.md && for i in 1 2 3; do echo "{\"session_id\":\"c\"}" | bash scripts/freno.sh 2>/dev/null; [ $? -eq 2 ] || exit 1; done; echo "{\"session_id\":\"c\"}" | bash scripts/freno.sh 2>&1 | grep -q "3 vueltas sin verde"'
DOS='[ -f scripts/hilos.sh ] && echo "{\"hilos\":[{\"rama\":\"a\",\"archivos\":[\"x\"]},{\"rama\":\"b\",\"archivos\":[\"x\"]}]}" > ../p.json && ! bash scripts/hilos.sh $PWD/../p.json --dry-run >/dev/null'
CUATRO='[ -f scripts/hilos.sh ] && jq -n "{hilos: [range(4) | {rama: \"r\(.)\", archivos: [\"f\(.)\"]}]}" > ../p.json && ! bash scripts/hilos.sh $PWD/../p.json --dry-run >/dev/null'

title "06 · Varias a la vez"
check "el hito 1 está en main" "paso 1: git merge --no-ff hito-1-cuenta en main" \
  git -C $LAB merge-base --is-ancestor hito-1-cuenta main
check "el freno cuenta las vueltas también dentro de un worktree (para a la cuarta)" "paso 2: el contador en \$(git rev-parse --git-dir)" \
  bash -c "$FN; en_clon '$FRENO'"
check "hilos.sh rechaza un plan con un archivo en dos hilos" "paso 2: scripts/hilos.sh" bash -c "$FN; en_clon '$DOS'"
check "y uno de 4 hilos" "paso 2: como mucho 3 a la vez" bash -c "$FN; en_clon '$CUATRO'"
check "el plan está firmado en main (docs/hilos.json, que hilos.sh acepta)" "paso 3: docs/hilos.json en un commit de main" \
  bash -c "$FN; en_clon 'bash scripts/hilos.sh docs/hilos.json --dry-run >/dev/null'"
check "existe una rama por hilo del plan" "paso 4: bash scripts/hilos.sh docs/hilos.json" \
  bash -c "$FN; r=\$(ramas); [ -n \"\$r\" ] && for x in \$r; do git -C $LAB rev-parse -q --verify \$x >/dev/null || exit 1; done"
check "cada rama trae su PR (docs/pr/<rama>.md)" "paso 4: cada hilo deja su descripción" \
  bash -c "$FN; [ -n \"\$(ramas)\" ] || exit 1; for x in \$(ramas); do git -C $LAB show \$x:docs/pr/\$x.md >/dev/null 2>&1 || exit 1; done"
check "ninguna rama cambia un archivo que cambie otra" "paso 5: git diff --name-only main...<rama>" \
  bash -c "$FN; [ -n \"\$(ramas)\" ] || exit 1; b=\$(git -C $LAB log -1 --format=%H main -- docs/hilos.json); for x in \$(ramas); do git -C $LAB diff --name-only \$b \$x; done | sort | uniq -d | grep -q . && exit 1 || exit 0"
check "cada rama está en verde por separado" "paso 5: bash scripts/check.sh en cada worktree" \
  bash -c "$FN; [ -n \"\$(ramas)\" ] || exit 1; for x in \$(ramas); do en_clon \"git checkout -q \$x && git branch -q -f main origin/main && bash scripts/check.sh >/dev/null 2>&1\" || exit 1; done"
check "las tres están unidas en main y main sigue en verde" "paso 6: git merge de cada rama y check.sh" \
  bash -c "$FN; [ -n \"\$(ramas)\" ] || exit 1; for x in \$(ramas); do git -C $LAB merge-base --is-ancestor \$x main || exit 1; done; en_clon 'bash scripts/check.sh >/dev/null 2>&1'"
summary
