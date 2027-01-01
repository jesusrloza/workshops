#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
Q=~/.config/containers/systemd
if pre_mode; then
  title "11 · Antes de empezar"
  pre_systemd
  pre_port 8080
  pre_port 5050
  pre_name lab-web
  pre_image localhost/lab-app:1.0 "constrúyela en el ejercicio 06, paso 5"
  pre_done
fi

title "11 · Quadlet / systemd"
check "existe $Q/lab-web.container" "paso 2: cp quadlet/lab-web.container $Q/" file_exists "$Q/lab-web.container"
check "systemd conoce lab-web.service" "systemctl --user daemon-reload" \
  bash -c "systemctl --user cat lab-web.service"
check "lab-web.service está activo" "systemctl --user start lab-web.service" \
  systemctl --user is-active lab-web.service
check "el contenedor lab-web lo gestiona systemd" "arráncalo con systemctl, no con podman run" \
  bash -c "podman inspect -f '{{index .Config.Labels \"PODMAN_SYSTEMD_UNIT\"}}' lab-web | grep -q lab-web.service"
check "lab-web tiene AutoUpdate=registry" "añade AutoUpdate=registry en [Container]" \
  bash -c "podman auto-update --dry-run --format '{{.Unit}}' | grep -q lab-web.service"
check "lab-kube.service está activo (paso 7)" "copia lab-kube.yaml y lab-kube.kube, daemon-reload, start" \
  systemctl --user is-active lab-kube.service
summary
