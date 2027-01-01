#!/usr/bin/env bash
# Revisa que tu máquina esté lista para el taller.  Uso: bash scripts/doctor.sh
source "$(dirname "$0")/lib.sh"
title "Herramientas"
check "un agente: claude, codex u opencode" "instala uno; los comandos de la guía usan claude" bash -c 'command -v claude || command -v codex || command -v opencode'
check "Node.js 22.20 o posterior" "https://nodejs.org" node -e 'const [a,b]=process.versions.node.split(".").map(Number); process.exit(a>22||(a===22&&b>=20)?0:1)'
check "git" "instala git" command -v git
check "jq" "instala jq" command -v jq
summary "✅ Todo listo. Empieza por docs/index.html"
