#!/usr/bin/env bash
# Revisa que tu máquina esté lista para el taller.  Uso: bash scripts/doctor.sh
source "$(dirname "$0")/lib.sh"
title "Herramientas"
check "podman instalado" "instala Podman 5: https://podman.io/docs/installation" command -v podman
check "podman funciona sin root" "revisa /etc/subuid y /etc/subgid (taller de Podman, 00b)" podman info
check "curl instalado" "instálalo con el gestor de paquetes" command -v curl
check "jq instalado" "instálalo con el gestor de paquetes (apt install jq, dnf install jq…)" command -v jq
title "Imágenes (bájalas antes de la sesión: son grandes)"
check "n8n 3.5.6 (1,45 GB)" "podman pull $N8N_IMAGE" image_exists "$N8N_IMAGE"
check "Mailpit 1.35.0 (38 MB, desde el 06)" "podman pull docker.io/axllent/mailpit:v1.35.0" image_exists docker.io/axllent/mailpit:v1.35.0
check "Postgres 17.12 (~300 MB, desde el 07)" "podman pull docker.io/library/postgres:17.12-alpine" image_exists docker.io/library/postgres:17.12-alpine
summary "✅ Todo listo. Empieza por docs/index.html"
