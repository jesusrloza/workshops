#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
g() { git -C "$LAB" "$@"; }
if pre_mode; then
  title "02 · Antes de empezar"
  check "el juego está en $LAB con su repo (ejercicio 01)" "haz el 01: cp -r juego $LAB y git init" \
    bash -c "git -C $LAB rev-parse --verify HEAD"
  check "tiene AGENTS.md con la regla sobre tests/ (ejercicio 01)" "ejercicio 01, paso 3" grep -q 'tests/' "$LAB/AGENTS.md"
  check "las pruebas pasan antes de empezar" "cd $LAB && bun test" bash -c "cd $LAB && bun test >/dev/null 2>&1"
  pre_done
fi

# ¿Algún commit posterior al contrato toca a la vez tests/ y el código (src/ o public/)?
mezclados() {
  local c
  for c in $(git -C "$1" rev-list contrato..HEAD); do
    git -C "$1" show --name-only --format= "$c" | grep -q '^tests/' &&
      git -C "$1" show --name-only --format= "$c" | grep -qE '^(src|public)/' && { echo "mezcla: $c"; return 0; }
  done
  return 1
}

title "02 · Pruebas primero"
check "hay una prueba de caracterización con su snapshot" "paso 2: tests/foto.test.ts y bun test" \
  bash -c "[ -f $LAB/tests/foto.test.ts ] && [ -f $LAB/tests/__snapshots__/foto.test.ts.snap ]"
check "existe la etiqueta contrato" "paso 3: git tag contrato" bash -c "git -C $LAB rev-parse -q --verify refs/tags/contrato"
check "el commit del contrato solo trae pruebas" "paso 3: git add tests (nada de src/ en ese commit)" \
  bash -c "! git -C $LAB show --name-only --format= contrato | grep -qv '^tests/'"
check "la especificación de la luz dorada no ha cambiado desde el contrato" "paso 4: el agente no toca tests/dorada.test.ts" \
  bash -c "git -C $LAB cat-file -e contrato:tests/dorada.test.ts && git -C $LAB diff --quiet contrato HEAD -- tests/dorada.test.ts"
check "ningún commit mezcla cambios en tests/ y en el código" "paso 5: el ajuste del contrato, en su propio commit" \
  bash -c "$(declare -f mezclados); ! mezclados $LAB"
check "hay commits después del contrato (la implementación)" "paso 5" bash -c "[ \$(git -C $LAB rev-list --count contrato..HEAD) -ge 1 ]"
check "todas las pruebas pasan" "paso 5: bun test" bash -c "cd $LAB && bun test >/dev/null 2>&1"
check "el cliente dibuja las luces doradas" "paso 4: el cliente usa l.valor" grep -q 'valor' "$LAB/public/index.html"
check "todo está en un commit" "git status en $LAB" bash -c "[ -z \"\$(git -C $LAB status --porcelain)\" ]"
summary
