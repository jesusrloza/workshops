#!/usr/bin/env bash
# Revisa que tu máquina esté lista para el taller.  Uso: bash scripts/doctor.sh
source "$(dirname "$0")/lib.sh"
title "Herramientas"
check "bash instalado" "instala bash" command -v bash
summary "✅ Todo listo. Empieza por docs/index.html"
