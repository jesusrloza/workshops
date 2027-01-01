#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "10 · Antes de empezar"
  pre_port 5000
  check "podman-compose está instalado" "sudo apt install podman-compose" command -v podman-compose
  pre_pod pod_lab-compose
  pre_done
fi

title "10 · Compose"
check "podman-compose está instalado" "sudo apt install podman-compose" command -v podman-compose
check "lab-compose_redis_1 corre" "cd exercises/10-compose && podman-compose up -d" container_running lab-compose_redis_1
check "lab-compose_app_1 corre" "podman-compose logs app para ver el error" container_running lab-compose_app_1
check "se construyó localhost/lab-app:compose" "la sección build: del compose" image_exists localhost/lab-app:compose
check "existe el volumen lab-compose_redis-data" "volumes: redis-data" volume_exists lab-compose_redis-data
check "la app cuenta visitas vía el servicio 'redis'" "REDIS_HOST: redis" \
  bash -c "curl -fsS --max-time 5 localhost:5000 | grep -Eq 'Visitas: <b>[0-9]+'"
summary
