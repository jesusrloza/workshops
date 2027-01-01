#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
JSON=lab/luciernagas-revision.json
if pre_mode; then
  title "07 · Antes de empezar"
  check "las rondas del 06 están en $LAB" "haz el 06" file_exists "$LAB/tests/ronda.test.ts"
  check "el repo del juego está limpio (todo en commits)" "cd $LAB && git status" bash -c "[ -z \"\$(git -C $LAB status --porcelain)\" ]"
  check "no quedan worktrees de otra vez" "git worktree list" bash -c "[ \$(git -C $LAB worktree list | wc -l) -eq 1 ]"
  check "jq está instalado" "sudo apt install jq (o dnf)" bash -c "command -v jq"
  pre_done
fi

# Crea un commit que cambia tests/ y src/ a la vez en un worktree temporal y pasa ci.sh: debe fallar
regla_caza_mezcla() {
  local t base
  t=$(mktemp -d) base=$(git -C "$LAB" rev-parse HEAD)
  git -C "$LAB" worktree add -q --detach "$t/w" HEAD || return 1
  (cd "$t/w" && echo "// a" >> src/motor.ts && echo "// b" >> tests/limite.test.ts &&
    git -c user.name=check -c user.email=check@example.invalid commit -qam mezcla &&
    ! BASE=$base bash scripts/ci.sh >/dev/null 2>&1)
  local rc=$?
  git -C "$LAB" worktree remove --force "$t/w"; rm -rf "$t"
  return $rc
}

title "07 · CI y modo headless"
check "existe scripts/ci.sh" "paso 2" file_exists "$LAB/scripts/ci.sh"
check "ci.sh pasa en main" "paso 3: bash scripts/ci.sh" bash -c "cd $LAB && bash scripts/ci.sh >/dev/null 2>&1"
check "ci.sh rechaza un commit que cambia tests/ y el código a la vez" "paso 2: la regla de los commits" \
  bash -c "LAB=$LAB; $(declare -f regla_caza_mezcla); regla_caza_mezcla"
check "el workflow es YAML válido y ejecuta scripts/ci.sh" "paso 2: .github/workflows/ci.yml" \
  bash -c "cd $LAB && python3 -c 'import yaml,sys; w=yaml.safe_load(open(\".github/workflows/ci.yml\")); sys.exit(0 if \"bash scripts/ci.sh\" in str(w) else 1)'"
check "el workflow trae toda la historia (fetch-depth: 0)" "paso 2: la regla necesita los commits" grep -q 'fetch-depth: 0' "$LAB/.github/workflows/ci.yml"
check "el workflow solo puede leer el repo" "paso 2: permissions: contents: read" grep -q 'contents: read' "$LAB/.github/workflows/ci.yml"
check "ci.sh y el workflow están en un commit" "paso 3" \
  bash -c "[ -z \"\$(git -C $LAB status --porcelain)\" ] && git -C $LAB ls-files --error-unmatch scripts/ci.sh .github/workflows/ci.yml >/dev/null"
check "la revisión headless es JSON válido, sin error y con respuesta" "paso 5: claude -p … --output-format json > ../luciernagas-revision.json" \
  bash -c "jq -e '.is_error == false and (.result | length > 0) and (.total_cost_usd | type == \"number\")' $JSON >/dev/null"
H="$LAB/.claude/hooks/al-terminar.sh"
stop_rc() {  # $1: carpeta del proyecto; imprime el código de salida del hook
  echo "{\"session_id\":\"check-$$-$RANDOM\"}" | CLAUDE_PROJECT_DIR="$1" bash "$H" >/dev/null 2>&1; echo $?
}
check "el hook Stop deja terminar si ci.sh pasa (exit 0)" "paso 7: bash scripts/ci.sh >&2 && exit 0" \
  bash -c "$(declare -f stop_rc); H=$H; [ \$(stop_rc $LAB) = 0 ]"
check "el hook Stop manda de vuelta si ci.sh falla (exit 2, no 1)" "paso 7: exit 2; con 1, Claude Code cree que el hook está roto" \
  bash -c "$(declare -f stop_rc); H=$H; T=\$(mktemp -d)/p; git -C $LAB worktree add -q --detach \$T &&
    sed -i 's/MAX_JUGADORES = 8/MAX_JUGADORES = 7/' \$T/src/motor.ts; rc=\$(stop_rc \$T); git -C $LAB worktree remove --force \$T; [ \$rc = 2 ]"
check "settings.json registra el hook en Stop" "paso 7: hooks.Stop en .claude/settings.json" \
  bash -c "jq -e '[.hooks.Stop[].hooks[].command] | any(test(\"al-terminar\"))' $LAB/.claude/settings.json >/dev/null"
check "el agente no puede editar el hook, la configuración ni el check" "paso 7: Edit(/.claude/hooks/**), Edit(/.claude/settings*.json), Edit(/scripts/ci.sh)" \
  bash -c "jq -e '.permissions.deny | (index(\"Edit(/.claude/hooks/**)\") and index(\"Edit(/.claude/settings*.json)\") and index(\"Edit(/scripts/ci.sh)\"))' $LAB/.claude/settings.json >/dev/null"
check "REVIEW.md y CODEOWNERS (con tests/) están en el repo" "paso 8" \
  bash -c "git -C $LAB ls-files --error-unmatch REVIEW.md .github/CODEOWNERS >/dev/null && grep -q '^/tests/' $LAB/.github/CODEOWNERS"
check "el worktree roto se recogió" "paso 6: git worktree remove ../luciernagas-roto" \
  bash -c "[ \$(git -C $LAB worktree list | wc -l) -eq 1 ] && [ ! -e lab/luciernagas-roto ]"
summary
