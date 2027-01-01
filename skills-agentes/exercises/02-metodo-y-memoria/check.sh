#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/memoria
if pre_mode; then
  title "02 · Antes de empezar"
  check "claude está instalado" "instala Claude Code, o pega los encargos en tu agente" command -v claude
  check "node está instalado" "https://nodejs.org (22.20 o posterior)" command -v node
  check "lab/memoria, lab/brainmaxxing y lab/nueva no existen todavía" "ya hiciste este ejercicio: bash scripts/cleanup.sh para empezar de cero" \
    bash -c "! ls -d $LAB lab/brainmaxxing lab/nueva"
  pre_done
fi

# Notas nuevas en brain/ (las que no venían con brainmaxxing), en la rama main
notas() { git -C "$LAB" diff --name-only antes main -- brain | grep -v 'index.md$'; }

title "02 · Método y memoria"
check "brainmaxxing está instalado: skills, brain/ y hook" "paso 1" \
  bash -c "test -f $LAB/.claude/skills/reflect/SKILL.md && test -f $LAB/brain/index.md && grep -q inject-brain $LAB/.claude/settings.json"
check "hay una nota nueva en brain/, y habla de los 10 dígitos" "paso 2: corrige al agente y pide /reflect" \
  bash -c "git -C $LAB diff antes main -- brain | grep '^+' | grep -qE '10 (dígitos|cifras)'"
check "el índice enlaza la nota" "pídele al agente: añade la nota nueva a brain/index.md" \
  bash -c "$(declare -f notas); LAB=$LAB; for n in \$(notas); do n=\${n#brain/}; git -C $LAB show main:brain/index.md | grep -qF \"[[\${n%.md}\" && exit 0; done; exit 1"
check "con la nota, una sesión nueva usa 10 dígitos" "paso 3: el encargo en lab/nueva" grep -q 10 lab/nueva/encargos.js
summary
