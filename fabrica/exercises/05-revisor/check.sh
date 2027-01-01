#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/bodega
RAMA=hito-1-cuenta
if pre_mode; then
  title "05 · Antes de empezar"
  check "el 04 está hecho (la rama $RAMA con su PR)" "haz el 04: bash exercises/04-linea/check.sh" \
    bash -c "git -C $LAB show $RAMA:docs/pr/hito-1.md >/dev/null 2>&1"
  check "claude está instalado (u otro agente)" "ver docs.claude.com/claude-code" command -v claude
  pre_done
fi

# Arma un clon de main con un cambio de prueba en un archivo y dice qué nivel le da riesgo.sh.
nivel() {
  local d; d=$(mktemp -d) || return 1
  (git clone -q "$LAB" "$d/b" && cd "$d/b" && git checkout -q -b prueba origin/main && echo "// cambio" >> "$1" &&
    git -c user.name=lab -c user.email=lab@ejemplo.lab commit -qam prueba && bash scripts/riesgo.sh origin/main prueba)
  rm -rf "$d"
}
# Siembra algo en un clon de la rama y dice si check.sh falla.
siembra_falla() {
  local d; d=$(mktemp -d) || return 1
  git clone -q "$LAB" "$d/b" && git -C "$d/b" checkout -q "$RAMA" && git -C "$d/b" branch -q main origin/main 2>/dev/null
  (cd "$d/b" && eval "$1" && ! bash scripts/check.sh >/dev/null 2>&1); local r=$?; rm -rf "$d"; return $r
}
FN="$(declare -f nivel siembra_falla); LAB=$LAB; RAMA=$RAMA"
COMENTA='for i in $(seq 30); do echo "// suma uno al contador $i"; echo "n = n + 1;"; done > src/contador.ts'

title "05 · Revisor nuevo y riesgo"
check "REVIEW.md es corto (40 líneas o menos) y dice qué bloquea" "paso 1: REVIEW.md en la raíz de $LAB" \
  bash -c "f=$LAB/REVIEW.md; [ -f \$f ] && [ \$(wc -l < \$f) -le 40 ] && grep -q 'bloquea' \$f"
check "las reglas deny protegen REVIEW.md y scripts/" "paso 1: .claude/settings.json" \
  bash -c "jq -e '.permissions.deny | (index(\"Edit(/REVIEW.md)\") and index(\"Edit(/scripts/**)\"))' $LAB/.claude/settings.json >/dev/null"
check "riesgo.sh marca un cambio en src/multas.ts como alto" "paso 2: scripts/riesgo.sh" \
  bash -c "$FN; nivel src/multas.ts | grep -q 'riesgo: alto'"
check "y uno en docs/ como bajo" "paso 2: lo que no es código no necesita a nadie" \
  bash -c "$FN; nivel docs/maquetas/decisiones.md | grep -q 'riesgo: bajo'"
check "revisar.sh tiene tope de 3 rondas" "paso 3: scripts/revisar.sh" \
  bash -c "grep -q 'for ronda in 1 2 3' $LAB/scripts/revisar.sh"
check "la rama trae la revisión (entre 1 y 3 rondas)" "paso 3: docs/pr/$RAMA-revision-N.md, en un commit" \
  bash -c "n=\$(git -C $LAB ls-tree --name-only $RAMA docs/pr/ | grep -c '$RAMA-revision-[0-9]*\.md'); [ \$n -ge 1 ] && [ \$n -le 3 ]"
check "la última ronda no bloquea" "paso 3: si quedó bloqueada tras 3 rondas, decide tú y anótalo" \
  bash -c "f=\$(git -C $LAB ls-tree --name-only $RAMA docs/pr/ | grep '$RAMA-revision-' | sort | tail -n1); ! git -C $LAB show $RAMA:\$f | grep -q '^- \*\*bloquea'"
check "check.sh pasa en la rama" "paso 4: bash scripts/check.sh" \
  bash -c "$FN; siembra_falla true; [ \$? -ne 0 ]"
check "check.sh rechaza un NOTAS.md que nadie pidió" "paso 4: pasivo.sh dentro de check.sh" \
  bash -c "$FN; siembra_falla 'echo \"# Notas\" > NOTAS.md'"
check "check.sh rechaza un diff lleno de comentarios que repiten el código" "paso 4: pasivo.sh, 1 de cada 4 como máximo" \
  bash -c "$FN; siembra_falla '$COMENTA'"
summary
