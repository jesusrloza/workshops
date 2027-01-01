#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
if pre_mode; then
  title "06 · Antes de empezar"
  check "el servidor MCP del 05 está en $LAB" "haz el 05" file_exists "$LAB/mcp/repo.ts"
  check "el repo del juego está limpio (todo en commits)" "cd $LAB && git status" bash -c "[ -z \"\$(git -C $LAB status --porcelain)\" ]"
  check "las pruebas pasan antes de empezar" "cd $LAB && bun test" bash -c "cd $LAB && bun test >/dev/null 2>&1"
  check "no quedan worktrees de otra vez" "git worktree remove ../luciernagas-limite (y -ronda)" \
    bash -c "[ \$(git -C $LAB worktree list | wc -l) -eq 1 ]"
  pre_done
fi

title "06 · En paralelo"
check "existen las pruebas del límite y de las rondas" "paso 3" \
  bash -c "[ -f $LAB/tests/limite.test.ts ] && [ -f $LAB/tests/ronda.test.ts ]"
for c in "Contrato: límite" "Contrato: rondas"; do
  check "«$c» es un commit solo con pruebas" "paso 3: git add tests, nada más" \
    bash -c "h=\$(git -C $LAB log --format=%H --grep='^$c' -n1); [ -n \"\$h\" ] && ! git -C $LAB show --name-only --format= \$h | grep -qv '^tests/'"
done
check "las dos ramas se unieron con un merge" "paso 6: git merge limite y git merge ronda" \
  bash -c "[ \$(git -C $LAB rev-list --merges --count HEAD) -ge 1 ]"
check "todas las pruebas pasan en main" "paso 6: bun test" bash -c "cd $LAB && bun test >/dev/null 2>&1"
check "el servidor compila" "paso 6: bun build" bash -c "cd $LAB && bun build src/servidor.ts --target=bun --outdir=/tmp/luciernagas-build >/dev/null 2>&1"
check "los worktrees se recogieron" "paso 7: git worktree remove" \
  bash -c "[ \$(git -C $LAB worktree list | wc -l) -eq 1 ] && [ ! -e lab/luciernagas-limite ] && [ ! -e lab/luciernagas-ronda ]"
check "las ramas limite y ronda ya no existen (estaban unidas)" "paso 7: git branch -d limite ronda" \
  bash -c "! git -C $LAB rev-parse -q --verify refs/heads/limite && ! git -C $LAB rev-parse -q --verify refs/heads/ronda"
check "todo está en un commit" "paso 6" bash -c "[ -z \"\$(git -C $LAB status --porcelain)\" ]"
summary
