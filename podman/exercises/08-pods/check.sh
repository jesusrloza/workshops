#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "08 · Antes de empezar"
  pre_port 5000
  pre_port 8090
  pre_image localhost/lab-app:1.0 "constrúyela en el ejercicio 06, paso 5"
  pre_pod lab-pod
  pre_name lab-pod-app
  pre_name lab-pod-redis
  pre_done
fi

title "08 · Pods"
check "existe el pod lab-pod" "podman pod create --name lab-pod -p 5000:5000" pod_exists lab-pod
check "lab-pod está Running" "podman pod start lab-pod" pod_running lab-pod
check "lab-pod-redis pertenece a lab-pod" "podman run -d --pod lab-pod --name lab-pod-redis ..." \
  bash -c "podman ps -a --filter pod=lab-pod --format '{{.Names}}' | grep -qx lab-pod-redis"
check "lab-pod-app pertenece a lab-pod" "podman run -d --pod lab-pod --name lab-pod-app ..." \
  bash -c "podman ps -a --filter pod=lab-pod --format '{{.Names}}' | grep -qx lab-pod-app"
check "la app habla con Redis por 127.0.0.1" "-e REDIS_HOST=127.0.0.1" \
  bash -c "podman inspect -f '{{range .Config.Env}}{{println .}}{{end}}' lab-pod-app | grep -qx REDIS_HOST=127.0.0.1"
check "el pod publica 5000 y la app cuenta visitas" "el -p va en 'podman pod create'" \
  bash -c "curl -fsS --max-time 5 localhost:5000 | grep -Eq 'Visitas: <b>[0-9]+'"
summary
