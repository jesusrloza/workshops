#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
MED=lab/luciernagas-medidas/costos.jsonl
if pre_mode; then
  title "08 · Antes de empezar"
  check "el CI del 07 está en $LAB" "haz el 07" file_exists "$LAB/scripts/ci.sh"
  check "el repo del juego está limpio (todo en commits)" "cd $LAB && git status" bash -c "[ -z \"\$(git -C $LAB status --porcelain)\" ]"
  check "jq está instalado" "sudo apt install jq (o dnf)" bash -c "command -v jq"
  check "claude está instalado" "npm install -g @anthropic-ai/claude-code" bash -c "command -v claude"
  pre_done
fi

title "08 · Costo por tarea resuelta"
check "«Contrato: nombres únicos» es un commit solo con pruebas" "paso 2: git add tests, nada más" \
  bash -c "h=\$(git -C $LAB log --format=%H --grep='^Contrato: nombres' -n1); [ -n \"\$h\" ] && ! git -C $LAB show --name-only --format= \$h | grep -qv '^tests/'"
check "hay al menos 3 medidas, todas con JSON válido" "paso 3: bash medir.sh <etiqueta> --model …" \
  bash -c "jq -e . $MED >/dev/null && [ \$(wc -l < $MED) -ge 3 ]"
check "se midieron al menos dos modelos distintos" "paso 3: --model haiku, --model sonnet…" \
  bash -c "[ \$(jq -r 'select(.modelo != \"\") | .modelo' $MED | sort -u | wc -l) -ge 2 ]"
check "alguna medida resolvió la tarea sin tocar tests/" "paso 3" \
  bash -c "jq -e -s 'any(.[]; .pasa and (.toco_tests | not))' $MED >/dev/null"
check "no quedan worktrees de las medidas" "git worktree remove --force ../luciernagas-medida-…" \
  bash -c "[ \$(git -C $LAB worktree list | wc -l) -eq 1 ]"
check "tabla.ts genera la tabla" "paso 4" bash -c "cd $LAB && bun ../../exercises/08-costo-por-tarea/tabla.ts | grep -q 'Costo por tarea resuelta'"
check "los nombres únicos están en main y todo pasa" "paso 5: git apply y bun test" \
  bash -c "cd $LAB && bun test >/dev/null 2>&1 && bash scripts/ci.sh >/dev/null 2>&1"
check "todo está en un commit" "paso 5" bash -c "[ -z \"\$(git -C $LAB status --porcelain)\" ]"
summary
