#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/web
if pre_mode; then
  title "03 · Antes de empezar"
  check "claude está instalado" "instala Claude Code, o pega los encargos en tu agente" command -v claude
  check "node está instalado" "https://nodejs.org (22.20 o posterior)" command -v node
  check "jq está instalado" "instala jq" command -v jq
  check "lab/web no existe todavía" "ya hiciste este ejercicio: bash scripts/cleanup.sh para empezar de cero" test ! -e "$LAB"
  pre_done
fi

title "03 · Mejores interfaces"
check "frontend-design está instalado en el proyecto" "paso 2: npx skills add…" grep -q '^name: frontend-design' "$LAB/.claude/skills/frontend-design/SKILL.md"
for p in sin con; do
  check "$p.html existe y no carga nada de fuera" "pasos 1 y 2: el encargo pide un solo archivo" \
    bash -c "test -s $LAB/$p.html && ! grep -qE 'src=\"https?://|<link[^>]*href=\"https?://|@import|url\(.?https?:' $LAB/$p.html"
  check "$p.html pasó por el detector" "paso 3: npx impeccable detect --json" jq -e 'type == "array"' "$LAB/$p-avisos.json"
done
printf '  Avisos del detector: %s sin el skill, %s con frontend-design\n' "$(jq length "$LAB/sin-avisos.json" 2>/dev/null)" "$(jq length "$LAB/con-avisos.json" 2>/dev/null)"
summary
