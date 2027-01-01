#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
H=.claude/hooks/proteger-tests.ts
if pre_mode; then
  title "04 · Antes de empezar"
  check "el juego está en $LAB con su repo (ejercicio 01)" "haz el 01" bash -c "git -C $LAB rev-parse --verify HEAD"
  check "las pruebas pasan antes de empezar" "cd $LAB && bun test" bash -c "cd $LAB && bun test >/dev/null 2>&1"
  pre_done
fi

# Código de salida del hook con el JSON $1 (lo que Claude Code le envía por stdin)
hook() { (cd "$LAB" && printf '%s' "$1" | bun "$H" >/dev/null 2>&1); echo $?; }

title "04 · Hooks y permisos"
check "existe el hook $H" "paso 2" file_exists "$LAB/$H"
check "bloquea Edit en tests/ (exit 2)" "paso 2: tool_input.file_path dentro de tests/" \
  bash -c "$(declare -f hook); LAB=$LAB H=$H; [ \$(hook '{\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"tests/dorada.test.ts\"}}') = 2 ]"
check "deja pasar Edit en src/ (exit 0)" "paso 2: solo tests/" \
  bash -c "$(declare -f hook); LAB=$LAB H=$H; [ \$(hook '{\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"src/motor.ts\"}}') = 0 ]"
check "bloquea --update-snapshots" "paso 3" \
  bash -c "$(declare -f hook); LAB=$LAB H=$H; [ \$(hook '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"bun test --update-snapshots\"}}') = 2 ]"
check "bloquea sed -i sobre tests/" "paso 3" \
  bash -c "$(declare -f hook); LAB=$LAB H=$H; [ \$(hook '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"sed -i s/3/1/ tests/dorada.test.ts\"}}') = 2 ]"
check "deja pasar bun test (exit 0)" "paso 3: no bloquees lo que solo lee" \
  bash -c "$(declare -f hook); LAB=$LAB H=$H; [ \$(hook '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"bun test tests/foto.test.ts 2>&1\"}}') = 0 ]"
check "settings.json es JSON válido y registra el hook en PreToolUse" "paso 4" \
  bash -c "cd $LAB && bun -e 'const s=await Bun.file(\".claude/settings.json\").json(); const h=JSON.stringify(s.hooks?.PreToolUse??[]); process.exit(h.includes(\"proteger-tests.ts\")?0:1)'"
check "una regla deny cierra tests/ a las ediciones" "paso 5: Edit(/tests/**) en permissions.deny" grep -qF 'Edit(/tests/**)' "$LAB/.claude/settings.json"
check "las reglas deny impiden leer .env" "paso 5: Read(./.env) en permissions.deny" grep -q 'Read(./.env)' "$LAB/.claude/settings.json"
check "una regla deny cierra lo que no se deshace (git reset --hard)" "paso 5: Bash(git reset --hard*)" grep -qF 'Bash(git reset --hard' "$LAB/.claude/settings.json"
check "todo está en un commit" "paso 6" bash -c "[ -z \"\$(git -C $LAB status --porcelain)\" ] && git -C $LAB ls-files --error-unmatch .claude/settings.json >/dev/null"
summary
