#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "03 · Antes de empezar"
  pre_podman
  pre_alpine
  pre_name lab-tmp
  pre_done
fi

title "03 · Imágenes"
check "existe localhost/lab-alpine:curl" "pasos 6-7: podman commit / podman load" image_exists localhost/lab-alpine:curl
check "lab-alpine:curl trae curl" "el contenedor del commit debe haber instalado curl" \
  podman run --rm localhost/lab-alpine:curl curl --version
check "exportaste /tmp/lab-alpine-curl.tar" "podman save -o /tmp/lab-alpine-curl.tar localhost/lab-alpine:curl" \
  file_exists /tmp/lab-alpine-curl.tar
check "el .tar contiene un manifest" "vuelve a hacer podman save" \
  bash -c "tar tf /tmp/lab-alpine-curl.tar | grep -q manifest.json"
check "quitaste el tag localhost/lab-alpine:base (paso 9)" "podman rmi localhost/lab-alpine:base" \
  bash -c "! podman image exists localhost/lab-alpine:base"
check "no quedan contenedores lab-tmp" "podman rm lab-tmp" bash -c "! podman container exists lab-tmp"
summary
