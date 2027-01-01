#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/panaderia
if pre_mode; then
  title "01 · Antes de empezar"
  check "claude está instalado" "instala Claude Code, o pega los encargos en tu agente" command -v claude
  check "node está instalado" "https://nodejs.org (22.20 o posterior)" command -v node
  check "lab/panaderia no existe todavía" "ya hiciste este ejercicio: bash scripts/cleanup.sh para empezar de cero" test ! -e "$LAB"
  pre_done
fi

# pruebas RAMA: extrae la rama en una carpeta temporal y pasa sus pruebas
pruebas() {
  local d rc; d=$(mktemp -d)
  git -C "$LAB" archive "$1" | tar x -C "$d" && (cd "$d" && node --test) && rc=0 || rc=1
  rm -rf "$d"; return $rc
}
lineas() { git -C "$LAB" diff --numstat "main...$1" | awk '{s+=$1} END {print s+0}'; }

title "01 · Menos código"
check "ponytail está instalado en el proyecto" "paso 3: npx skills add…" grep -q '^name: ponytail' "$LAB/.claude/skills/ponytail/SKILL.md"
for r in sin-skill con-ponytail; do
  check "la rama $r pide la fecha de recogida" "pasos 2 y 4: el encargo, y su commit" \
    bash -c "git -C $LAB show $r:index.html | grep -q 'type=\"date\"'"
  check "la rama $r pasa sus pruebas" "git -C $LAB switch $r && node --test" pruebas "$r"
done
printf '  Líneas añadidas: %s sin el skill, %s con ponytail\n' "$(lineas sin-skill)" "$(lineas con-ponytail)"
summary
