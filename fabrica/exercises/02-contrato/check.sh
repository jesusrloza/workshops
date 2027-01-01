#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/bodega
if pre_mode; then
  title "02 · Antes de empezar"
  check "el 01 está hecho (check.sh, CLAUDE.md, skill y reglas deny)" "haz el 01: bash exercises/01-entorno/check.sh" \
    bash -c "[ -f $LAB/scripts/check.sh ] && [ -f $LAB/.claude/settings.json ] && [ -f $LAB/.claude/skills/verify/SKILL.md ]"
  check "claude está instalado (u otro agente)" "ver docs.claude.com/claude-code" command -v claude
  pre_done
fi

# Corre las pruebas de aceptación en un clon, en la versión que se pida.
acepta() {
  local d; d=$(mktemp -d) || return 1
  git clone -q "$LAB" "$d/b" && git -C "$d/b" checkout -q "$1" && (cd "$d/b" && bun test tests/aceptacion >/dev/null 2>&1)
  local r=$?; rm -rf "$d"; return $r
}

title "02 · «Hecho» antes del código"
check "existe la etiqueta contrato-03" "paso 4: git tag contrato-03 en el commit del contrato" git -C $LAB rev-parse -q --verify contrato-03
check "el commit del contrato solo trae spec, pruebas de aceptación y tickets" "paso 4: nada de src/ en ese commit" \
  bash -c "! git -C $LAB show --name-only --format= contrato-03 | grep -vE '^(specs/|tests/aceptacion/|datos/tickets.md$)' | grep -q ."
check "la spec tiene «Resuelto significa» y las decisiones firmadas" "pasos 2 y 3" \
  bash -c "f=\$(git -C $LAB show --name-only --format= contrato-03 | grep '^specs/.*\.md$' | head -1); [ -n \"\$f\" ] && grep -q '^## Resuelto significa' $LAB/\$f && grep -q '^## Decisiones' $LAB/\$f"
check "hay una prueba de propiedades (cientos de casos con semilla)" "paso 2: el tipo b del prompt" \
  bash -c "grep -rqiE 'semilla|seed' $LAB/tests/aceptacion"
check "las pruebas de aceptación fallan en el contrato (antes del arreglo)" "paso 4: si pasan antes, no prueban el ticket" bash -c "$(declare -f acepta); LAB=$LAB; ! acepta contrato-03"
check "y pasan después del arreglo" "paso 5: el agente implementa" bash -c "$(declare -f acepta); LAB=$LAB; acepta HEAD"
check "nadie tocó el contrato después de firmarlo" "git diff contrato-03 -- specs tests/aceptacion" \
  bash -c "[ -z \"\$(git -C $LAB diff --name-only contrato-03 HEAD -- specs tests/aceptacion)\" ]"
check "scripts/check.sh pasa" "cd $LAB && bash scripts/check.sh" bash -c "cd $LAB && bash scripts/check.sh >/dev/null 2>&1"
summary
