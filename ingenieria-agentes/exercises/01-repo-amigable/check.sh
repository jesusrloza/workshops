#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
if pre_mode; then
  title "01 · Antes de empezar"
  check "Bun está instalado (1.4 o más)" "instálalo: https://bun.sh" \
    bash -c "bun --version | grep -Eq '^(1\.([4-9]|[1-9][0-9])|[2-9])\.'"
  check "git está instalado" "instala git con el gestor de paquetes" command -v git
  check "Claude Code está instalado (o tu harness)" "https://code.claude.com/docs (o usa OpenCode / Codex CLI)" \
    bash -c "command -v claude || command -v opencode || command -v codex"
  # cp -r sobre una carpeta que ya existe copia dentro de ella (lab/luciernagas/juego) y mezcla dos repos
  check "$LAB todavía no existe" "ya hay uno de antes: bash scripts/cleanup.sh para empezar de cero" bash -c "[ ! -e $LAB ]"
  pre_done
fi

# Las líneas del primer bloque ```bash bajo «## Verificar» de AGENTS.md
verificar() { awk '/^## Verificar/{s=1} s&&/^```bash/{b=1;next} b&&/^```/{exit} b&&NF' "$LAB/AGENTS.md"; }
# Ejecuta cada comando de «Verificar» dentro del repo del juego; falla con el primero que no salga con 0
ejecutar() { local c; while IFS= read -r c; do (cd "$LAB" && timeout 60 bash -c "$c" >/dev/null 2>&1) || { echo "falla: $c"; return 1; }; done < <(verificar); }

title "01 · El repo amigable"
check "el juego está en $LAB con su repo de git" "paso 1: cp -r juego $LAB y git init" \
  bash -c "git -C $LAB rev-parse --verify HEAD"
check "AGENTS.md existe" "paso 3" file_exists "$LAB/AGENTS.md"
check "AGENTS.md es corto (100 líneas o menos)" "paso 3: lo que el agente no necesita en cada tarea, fuera" \
  bash -c "[ \$(wc -l < $LAB/AGENTS.md) -le 100 ]"
check "tiene una sección «## Verificar» con un bloque bash" "paso 3" \
  bash -c "$(declare -f verificar); LAB=$LAB; [ -n \"\$(verificar)\" ]"
check "cada comando de «Verificar» sale con 0" "paso 3: copia los comandos exactos y pruébalos" \
  bash -c "$(declare -f verificar ejecutar); LAB=$LAB; ejecutar"
check "«Verificar» incluye las pruebas (bun test)" "paso 3" \
  bash -c "$(declare -f verificar); LAB=$LAB; verificar | grep -q 'bun test'"
check "una regla protege las pruebas (tests/)" "paso 3, «Reglas»: el agente no toca tests/ para que pasen" \
  grep -q 'tests/' "$LAB/AGENTS.md"
check "sin énfasis en mayúsculas (IMPORTANT, MUST, NUNCA…)" "paso 3: escribe la regla como una frase normal, con su porqué" \
  bash -c "! grep -qwE 'IMPORTANT|MUST|NEVER|ALWAYS|IMPORTANTE|NUNCA|SIEMPRE|OBLIGATORIO' $LAB/AGENTS.md"
check "CLAUDE.md importa AGENTS.md" "paso 4: una línea  @AGENTS.md" \
  grep -qx '@AGENTS.md' "$LAB/CLAUDE.md"
check "AGENTS.md y CLAUDE.md están en un commit" "paso 4: git add y git commit" \
  bash -c "git -C $LAB ls-files --error-unmatch AGENTS.md CLAUDE.md >/dev/null && git -C $LAB diff --quiet HEAD -- AGENTS.md CLAUDE.md"
summary
