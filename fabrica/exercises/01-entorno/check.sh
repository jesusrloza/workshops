#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/bodega
if pre_mode; then
  title "01 · Antes de empezar"
  check "bun está instalado" "curl -fsSL https://bun.sh/install | bash" command -v bun
  check "claude está instalado (u otro agente)" "ver docs.claude.com/claude-code" command -v claude
  check "curl está instalado (check.sh lo usa)" "sudo apt install curl" command -v curl
  pre_done
fi

# check.sh tiene que fallar si se rompe algo: se prueba en un clon con un error a propósito.
rompe() {
  local d; d=$(mktemp -d) || return 1
  git clone -q "$1" "$d/b" && sed -i 's/retraso \* POR_DIA/retraso * POR_DIA + 1/' "$d/b/src/multas.ts" &&
    ! bash "$d/b/scripts/check.sh" >/dev/null 2>&1
  local r=$?; rm -rf "$d"; return $r
}

title "01 · La bodega y su entorno"
check "Bodega está en $LAB con su repo" "paso 1: cp -r proyecto $LAB y git init" bash -c "git -C $LAB rev-parse --verify HEAD"
check "scripts/check.sh pasa desde un clon limpio" "paso 2: bash scripts/check.sh en un git clone" \
  bash -c "d=\$(mktemp -d) && git clone -q $LAB \$d/b && bash \$d/b/scripts/check.sh >/dev/null 2>&1; r=\$?; rm -rf \$d; exit \$r"
check "scripts/check.sh falla si se rompe una multa" "paso 2: que salga con 1 cuando falla una prueba" bash -c "$(declare -f rompe); rompe $LAB"
check "CLAUDE.md es corto (30 líneas o menos) y dice cómo comprobar" "paso 3: solo lo que no se ve en el código" \
  bash -c "f=$LAB/CLAUDE.md; [ -f \$f ] && [ \$(wc -l < \$f) -le 30 ] && grep -q 'scripts/check.sh' \$f"
check "CLAUDE.md no grita (sin IMPORTANT, MUST ni NEVER)" "paso 3: cada regla en una frase normal, con su porqué" \
  bash -c "! grep -qE 'IMPORTANT|MUST|NEVER' $LAB/CLAUDE.md"
check "hay una skill verify que arranca la app con base en memoria" "paso 4: la escribe el agente" \
  bash -c "f=$LAB/.claude/skills/verify/SKILL.md; [ -f \$f ] && grep -q 'BODEGA_DB' \$f && grep -q 'salud\|/api/' \$f"
check "las reglas deny protegen check.sh, .claude/ y las pruebas de aceptación" "paso 5: .claude/settings.json" \
  bash -c "f=$LAB/.claude/settings.json; jq -e '.permissions.deny | (index(\"Edit(/scripts/check.sh)\") and index(\"Edit(/.claude/**)\") and index(\"Edit(/tests/aceptacion/**)\"))' \$f >/dev/null"
check "todo está en un commit" "git status en $LAB" bash -c "[ -z \"\$(git -C $LAB status --porcelain)\" ]"
summary
