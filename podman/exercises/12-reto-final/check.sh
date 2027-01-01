#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
DIR=$(cd "$(dirname "$0")" && pwd)
IMG=localhost/lab-final-app:1.0
envof() { podman image inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$IMG" 2>/dev/null; }

if pre_mode; then
  title "12 · Antes de empezar"
  pre_systemd
  pre_port 5080
  pre_image localhost/lab-app:1.0 "constrúyela en el ejercicio 06, paso 5"
  pre_pod lab-final
  pre_done
fi

title "12 · Reto final — 1. Imagen"
check "existe $DIR/Containerfile" "créalo en exercises/12-reto-final/" file_exists "$DIR/Containerfile"
check "existe la imagen $IMG" "podman build -t $IMG exercises/12-reto-final" image_exists "$IMG"
check "la imagen define APP_VERSION=1.0" "ENV APP_VERSION=1.0" bash -c "$(declare -f envof); IMG=$IMG; envof | grep -qx APP_VERSION=1.0"
check "la imagen tiene label lab=podman-lab" "LABEL lab=podman-lab" \
  test "$(podman image inspect -f '{{index .Config.Labels "lab"}}' "$IMG" 2>/dev/null)" = "podman-lab"
check "la imagen no corre como root" "USER app (o hereda de lab-app)" \
  bash -c "u=\$(podman image inspect -f '{{.Config.User}}' $IMG 2>/dev/null); [ -n \"\$u\" ] && [ \"\$u\" != root ] && [ \"\$u\" != 0 ]"

title "2. Stack declarativo"
check "existe $DIR/lab-final.yaml" "escribe el YAML" file_exists "$DIR/lab-final.yaml"
check "el YAML tiene un ConfigMap lab-final-config" "kind: ConfigMap" grep -q 'name: lab-final-config' "$DIR/lab-final.yaml"
check "el YAML tiene un PVC lab-final-data" "kind: PersistentVolumeClaim" grep -q 'name: lab-final-data' "$DIR/lab-final.yaml"
check "el pod lab-final corre" "systemctl --user start lab-final.service" pod_running lab-final
check "contenedores lab-final-redis y lab-final-app" "nombra los contenedores 'redis' y 'app'" \
  bash -c "container_running() { [ \"\$(podman inspect -f '{{.State.Running}}' \$1 2>/dev/null)\" = true ]; }; container_running lab-final-redis && container_running lab-final-app"
check "la app usa la imagen $IMG" "image: $IMG" \
  bash -c "podman inspect -f '{{.ImageName}}' lab-final-app | grep -q lab-final-app:1.0"
check "el volumen lab-final-data existe" "persistentVolumeClaim: claimName: lab-final-data" volume_exists lab-final-data
check "http://localhost:5080 cuenta visitas" "hostPort: 5080" \
  bash -c "curl -fsS --max-time 5 localhost:5080 | grep -Eq 'Visitas: <b>[0-9]+'"

title "3. Servicio"
check "existe ~/.config/containers/systemd/lab-final.kube" "crea el Quadlet" file_exists ~/.config/containers/systemd/lab-final.kube
check "lab-final.service está activo" "systemctl --user daemon-reload && systemctl --user start lab-final.service" \
  systemctl --user is-active lab-final.service

title "4. Resiliencia (reinicia el servicio: tarda unos segundos)"
persist() {
  local a b
  a=$(curl -fsS --max-time 5 localhost:5080 | grep -oE 'Visitas: <b>[0-9]+' | grep -oE '[0-9]+$') || return 1
  systemctl --user restart lab-final.service || return 1
  for _ in $(seq 1 20); do
    b=$(curl -fsS --max-time 2 localhost:5080 2>/dev/null | grep -oE 'Visitas: <b>[0-9]+' | grep -oE '[0-9]+$') && break
    sleep 1
  done
  [[ -n $b && $b -gt $a ]]
}
if systemctl --user is-active -q lab-final.service; then
  check "las visitas sobreviven a un restart" "redis-server --appendonly yes + volumen en /data" persist
else
  check "las visitas sobreviven a un restart" "primero activa el servicio" false
fi
summary
