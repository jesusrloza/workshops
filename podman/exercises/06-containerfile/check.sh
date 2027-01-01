#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "06 · Antes de empezar"
  pre_port 5000
  pre_name lab-app
  pre_name lab-naive
  check "hay salida a internet (el build descarga paquetes de PyPI)" "revisa tu conexión o proxy" curl -fsS --max-time 8 -o /dev/null https://pypi.org/simple/flask/
  pre_done
fi

title "06 · Containerfile"
check "existe localhost/lab-app:1.0" "podman build -t localhost/lab-app:1.0 exercises/06-containerfile/app" image_exists localhost/lab-app:1.0
check "la imagen no corre como root" "usa USER en el Containerfile" \
  test "$(podman image inspect -f '{{.Config.User}}' localhost/lab-app:1.0 2>/dev/null)" = "app"
check "la imagen tiene el label lab=podman-lab" "LABEL lab=\"podman-lab\"" \
  test "$(podman image inspect -f '{{index .Config.Labels "lab"}}' localhost/lab-app:1.0 2>/dev/null)" = "podman-lab"
check "lab-app está corriendo" "podman run -d --name lab-app -p 5000:5000 localhost/lab-app:1.0" container_running lab-app
check "http://localhost:5000/health responde ok" "¿publicaste -p 5000:5000?" http_contains http://localhost:5000/health '"status":"ok"'
summary
