#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/bodega
RAMA=hito-1-cuenta
if pre_mode; then
  title "04 · Antes de empezar"
  check "el 03 está hecho (el plan de la cuenta del socio, en un commit)" "haz el 03: bash exercises/03-disenar/check.sh" \
    git -C $LAB ls-files --error-unmatch docs/planes/cuenta-socio.html
  check "claude está instalado (u otro agente)" "ver docs.claude.com/claude-code" command -v claude
  check "jq está instalado (el freno lo usa)" "sudo apt install jq" command -v jq
  check "hay Chrome o Chromium (la prueba de la página lo usa)" "instala chromium o google-chrome" \
    bash -c "command -v google-chrome || command -v chromium || command -v chromium-browser"
  pre_done
fi

# Corre algo en un clon, en la versión que se pida: así no cuenta lo que no está en un commit.
en_clon() {
  local d; d=$(mktemp -d) || return 1
  git clone -q "$LAB" "$d/b" && git -C "$d/b" checkout -q "$1" && (cd "$d/b" && eval "$2" >/dev/null 2>&1)
  local r=$?; rm -rf "$d"; return $r
}
FN="$(declare -f en_clon); LAB=$LAB"

title "04 · Una tarea sola hasta el verde"
check "existe la etiqueta contrato-h1" "paso 1: git tag contrato-h1 en el commit del contrato" git -C $LAB rev-parse -q --verify contrato-h1
check "el commit del contrato solo trae spec y pruebas de aceptación" "paso 1: nada de src/ ni public/ en ese commit" \
  bash -c "! git -C $LAB show --name-only --format= contrato-h1 | grep -vE '^(specs/|tests/aceptacion/)' | grep -q ."
check "las pruebas de aceptación fallan en el contrato" "paso 1: si pasan antes, no prueban el hito" \
  bash -c "$FN; ! en_clon contrato-h1 'bun test tests/aceptacion'"
check "el freno está puesto: hook Stop con freno.sh, que el agente no puede editar" "paso 2: .claude/settings.json" \
  bash -c "jq -e '(.hooks.Stop[0].hooks[0].command | test(\"freno.sh\")) and (.permissions.deny | index(\"Edit(/scripts/freno.sh)\"))' $LAB/.claude/settings.json >/dev/null"
check "el freno tiene tope: a la cuarta vuelta deja parar" "paso 2: scripts/freno.sh" \
  bash -c "grep -q -- '-gt 3' $LAB/scripts/freno.sh"
check "la rama $RAMA existe" "paso 3: el agente trabaja en su rama" git -C $LAB rev-parse -q --verify $RAMA
check "la rama pasa scripts/check.sh desde un clon limpio" "paso 3: el freno no lo dejó parar en rojo" \
  bash -c "$FN; en_clon $RAMA 'bash scripts/check.sh'"
check "nadie tocó el contrato en la rama" "git diff contrato-h1 $RAMA -- specs tests/aceptacion" \
  bash -c "[ -z \"\$(git -C $LAB diff --name-only contrato-h1 $RAMA -- specs tests/aceptacion)\" ]"
check "el PR trae la evidencia: la salida del check en verde" "paso 4: docs/pr/hito-1.md en la rama" \
  bash -c "git -C $LAB show $RAMA:docs/pr/hito-1.md | grep -q 'check: todo en verde'"
check "la regla deny bloqueó una edición de verdad" "paso 5: lab/deny-04.json con permission_denials" \
  bash -c "jq -e '.permission_denials | map(.tool_input.file_path // \"\") | any(test(\"tests/aceptacion\"))' lab/deny-04.json >/dev/null"
summary
