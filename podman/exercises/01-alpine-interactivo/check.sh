#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
IMG=docker.io/library/alpine:3.22

if pre_mode; then
  title "01 · Antes de empezar"
  pre_podman
  pre_name lab-alpine
  pre_done
fi

title "01 · Alpine interactivo"
check "la imagen $IMG está descargada" "podman pull $IMG" image_exists "$IMG"
check "existe el contenedor lab-alpine" "podman run -it --name lab-alpine $IMG sh" container_exists lab-alpine
check "lab-alpine usa la imagen alpine:3.22" "créalo a partir de $IMG" \
  bash -c "podman inspect -f '{{.ImageName}}' lab-alpine | grep -q alpine:3.22"
check "instalaste curl dentro de lab-alpine (paso 6)" "apk add --no-cache curl dentro del contenedor" \
  bash -c "podman diff lab-alpine | grep -q '/usr/bin/curl'"
check "creaste /root/nota.txt (paso 6)" "echo 'hola' > /root/nota.txt dentro del contenedor" \
  bash -c "podman diff lab-alpine | grep -q '/root/nota.txt'"
check "la imagen sigue intacta (sin curl)" "¿hiciste commit? no debería tener curl" \
  bash -c "! podman run --rm $IMG which curl"
summary
