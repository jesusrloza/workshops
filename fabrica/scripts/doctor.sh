#!/usr/bin/env bash
# Revisa que tu máquina esté lista para el taller.  Uso: bash scripts/doctor.sh
source "$(dirname "$0")/lib.sh"
title "Herramientas"
check "bun instalado (el proyecto Bodega)" "curl -fsSL https://bun.sh/install | bash" command -v bun
check "git instalado" "sudo apt install git" command -v git
check "claude instalado (u otro agente de código)" "ver docs.claude.com/claude-code" command -v claude
check "jq instalado (para leer el costo de cada pedido)" "sudo apt install jq" command -v jq
summary "✅ Todo listo. Empieza por docs/index.html"
