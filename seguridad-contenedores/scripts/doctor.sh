#!/usr/bin/env bash
# Revisa que tu máquina esté lista para el taller.  Uso: bash scripts/doctor.sh
source "$(dirname "$0")/lib.sh"

title "Podman"
check "podman está instalado" "sudo apt install podman" command -v podman
check "podman responde (podman info)" "ejecuta 'podman info' y lee el error" podman info
check "modo rootless (sin sudo)" "no uses sudo con podman en este taller" \
  test "$(podman info --format '{{.Host.Security.Rootless}}' 2>/dev/null)" = "true"

title "Espacio y herramientas"
check "al menos 8 GB libres (bases de datos de Trivy y Grype: ~6 GB)" "libera espacio: podman system df te dice qué ocupa" free_gb 8
check "python3 instalado (para los check.sh)" "sudo apt install python3" command -v python3

title "Imágenes del taller (se descargan solas la primera vez)"
check "Trivy 0.77.0" "podman pull docker.io/aquasec/trivy:0.77.0" image_exists docker.io/aquasec/trivy:0.77.0
check "Grype 0.122.1" "podman pull docker.io/anchore/grype:v0.122.1" image_exists docker.io/anchore/grype:v0.122.1
check "volumen sc-cache con las bases de datos" "ejercicio 01, pasos 3 y 9" volume_exists sc-cache

summary "✅ Todo listo. Empieza por docs/index.html o exercises/01-escanear/"
