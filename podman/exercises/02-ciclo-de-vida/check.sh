#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "02 · Antes de empezar"
  pre_podman
  pre_name lab-reloj
  pre_name lab-reloj2
  pre_name lab-trap
  pre_done
fi

title "02 · Ciclo de vida"
check "existe lab-reloj" "paso 1: podman run -d --name lab-reloj ..." container_exists lab-reloj
check "lab-reloj está corriendo" "podman start lab-reloj" container_running lab-reloj
check "lab-reloj imprime 'tic' en sus logs" "revisa el comando del paso 1" \
  bash -c "podman logs --tail 5 lab-reloj 2>&1 | grep -q tic"
check "existe lab-reloj2" "paso 8" container_exists lab-reloj2
check "lab-reloj2 se creó con --init" "añade --init al podman run" \
  test "$(podman inspect -f '{{.HostConfig.Init}}' lab-reloj2 2>/dev/null)" = "true"
check "lab-reloj2 tiene --restart on-failure" "añade --restart on-failure" \
  test "$(podman inspect -f '{{.HostConfig.RestartPolicy.Name}}' lab-reloj2 2>/dev/null)" = "on-failure"
summary
