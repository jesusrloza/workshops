#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "09 · Antes de empezar"
  check "existe el pod lab-pod (del 08): el paso 1 genera YAML a partir de él" "haz antes el ejercicio 08 (sin su limpieza)" pod_exists lab-pod
  pre_port 5050
  pre_image localhost/lab-app:1.0 "constrúyela en el ejercicio 06, paso 5"
  pre_pod lab-kube
  pre_done
fi

title "09 · Kube YAML"
check "existe el pod lab-kube (creado con kube play)" "podman kube play exercises/09-kube-yaml/lab-kube.yaml" pod_exists lab-kube
check "lab-kube está Running" "podman kube play --replace exercises/09-kube-yaml/lab-kube.yaml" pod_running lab-kube
check "el PVC se convirtió en el volumen lab-kube-redis-data" "revisa el kind: PersistentVolumeClaim" volume_exists lab-kube-redis-data
check "el ConfigMap llegó a la app (REDIS_HOST)" "envFrom → configMapRef" \
  bash -c "podman inspect -f '{{range .Config.Env}}{{println .}}{{end}}' lab-kube-app | grep -qx REDIS_HOST=127.0.0.1"
check "la app tiene límite de memoria de 256Mi" "resources.limits.memory: 256Mi" \
  test "$(podman inspect -f '{{.HostConfig.Memory}}' lab-kube-app 2>/dev/null)" = "268435456"
check "http://localhost:5050 cuenta visitas" "hostPort: 5050" \
  bash -c "curl -fsS --max-time 5 localhost:5050 | grep -Eq 'Visitas: <b>[0-9]+'"
summary
