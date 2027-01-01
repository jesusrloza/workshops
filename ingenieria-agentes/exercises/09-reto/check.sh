#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
if pre_mode; then
  title "09 · Antes de empezar"
  check "las medidas del 08 están en main" "haz el 08" file_exists "$LAB/tests/nombres.test.ts"
  check "el repo del juego está limpio (todo en commits)" "cd $LAB && git status" bash -c "[ -z \"\$(git -C $LAB status --porcelain)\" ]"
  check "el CI del 07 pasa" "cd $LAB && bash scripts/ci.sh" bash -c "cd $LAB && bash scripts/ci.sh >/dev/null 2>&1"
  check "no quedan worktrees de otra vez" "git worktree list" bash -c "[ \$(git -C $LAB worktree list | wc -l) -eq 1 ]"
  pre_done
fi

# El último commit cuyo asunto empieza por $1
commit_de() { git -C "$LAB" log --format=%H --grep="^$1" -n1; }
PLAN=$(commit_de "Plan: limitador")
CONTRATO=$(commit_de "Contrato: limitador")

title "09 · Reto final"
check "el plan está en docs/planes/limitador.md, con tus decisiones" "pasos 1 y 2" \
  bash -c "grep -q '^## Decisiones' $LAB/docs/planes/limitador.md"
check "el plan va en un commit anterior al contrato" "paso 2: «Plan: limitador…», antes del contrato" \
  bash -c "[ -n '$PLAN' ] && [ -n '$CONTRATO' ] && git -C $LAB merge-base --is-ancestor $PLAN $CONTRATO"
check "«Contrato: limitador» es un commit solo con pruebas" "paso 3: git add tests, nada más" \
  bash -c "[ -n '$CONTRATO' ] && ! git -C $LAB show --name-only --format= $CONTRATO | grep -qv '^tests/'"
check "el contrato no ha cambiado desde su commit" "el agente no toca tests/limitador.test.ts" \
  bash -c "git -C $LAB diff --quiet $CONTRATO HEAD -- tests/limitador.test.ts"
check "después del contrato, ningún commit mezcla pruebas y código" "paso 5: el ajuste de una prueba, en su propio commit" \
  bash -c "cd $LAB && BASE=$CONTRATO bash scripts/ci.sh >/dev/null 2>&1"
check "la implementación llegó a main con un merge" "paso 6: git merge --no-ff limitador" \
  bash -c "[ \$(git -C $LAB rev-list --merges --count $CONTRATO..HEAD) -ge 1 ]"
check "el servidor usa el limitador" "paso 4" grep -q 'from "./limitador"' "$LAB/src/servidor.ts"
check "contra el servidor de verdad, lo que sobra se ignora" "paso 7: bun inundar.ts" \
  bash -c "cd $LAB && { PUERTO=4399 bun src/servidor.ts >/dev/null 2>&1 & s=\$!; sleep 1; bun ../../exercises/09-reto/inundar.ts >/dev/null 2>&1; r=\$?; kill \$s; exit \$r; }"
check "los worktrees se recogieron y todo está en un commit" "paso 6" \
  bash -c "[ \$(git -C $LAB worktree list | wc -l) -eq 1 ] && [ -z \"\$(git -C $LAB status --porcelain)\" ]"
summary
