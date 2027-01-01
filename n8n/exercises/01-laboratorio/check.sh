#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "01 · Antes de empezar"
  check "podman instalado" "instala podman 5" command -v podman
  check "jq instalado" "instálalo con el gestor de paquetes (apt install jq, dnf install jq…)" command -v jq
  pre_port 5678
  pre_name n8n-lab
  pre_volume n8n-lab-datos
  pre_done
fi

dir=$(dirname "$0")
title "01 · El laboratorio"
check "n8n-lab está corriendo" "paso 2" container_running n8n-lab
check "usa la imagen fijada ($N8N_IMAGE)" "paso 2: la etiqueta 3.5.6, no latest" \
  bash -c "[[ \$(podman inspect -f '{{.ImageName}}' n8n-lab) == $N8N_IMAGE ]]"
check "los datos van en el volumen n8n-lab-datos" "paso 2: -v n8n-lab-datos:/home/node/.n8n" \
  bash -c "podman inspect -f '{{range .Mounts}}{{.Name}}:{{.Destination}} {{end}}' n8n-lab | grep -q 'n8n-lab-datos:/home/node/.n8n'"
check "solo se publica en 127.0.0.1:5678" "paso 2: -p 127.0.0.1:5678:5678" \
  bash -c "podman port n8n-lab 5678 | grep -qx '127.0.0.1:5678'"
check "/healthz/readiness responde ok (n8n listo)" "¿terminó de arrancar? mira podman logs n8n-lab" http_contains localhost:5678/healthz/readiness '"ok"'
check "la cuenta de propietario está creada" "paso 4" owner_ready
check "existe el workflow «Hola, oficialía»" "paso 5" workflow_exists 'Hola, oficialía'
check "el workflow se ejecuta y da el aviso" "paso 6" workflow_runs HolaOficialia001 'La oficialía de partes está abierta'
check "lo exportaste a hola-exportado.json" "paso 8" \
  bash -c "jq -e '.[0].name == \"Hola, oficialía\"' $dir/hola-exportado.json"
summary
