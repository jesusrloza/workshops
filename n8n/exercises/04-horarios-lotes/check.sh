#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "04 · Antes de empezar"
  check "n8n-lab está corriendo" "podman start n8n-lab-api n8n-lab (o haz el 03)" container_running n8n-lab
  check "n8n-lab-api está corriendo" "podman start n8n-lab-api (o haz el 03)" container_running n8n-lab-api
  check "la API tiene PATCH y días inhábiles (versión del 04)" "podman restart n8n-lab-api: carga la versión nueva de lab/api" \
    bash -c "curl -fsS -H 'X-API-Key: villa-2026' localhost:8080/api/dias-inhabiles | grep -q Navidad"
  pre_done
fi

nada_recibido() { [[ $(api_total estado=recibida) == 0 ]]; }
title "04 · Horarios, paginación y lotes"
id=$(workflow_id 'Turnar recibidas')
check "existe el workflow «Turnar recibidas»" "paso 2" test -n "$id"
check "tiene un Schedule Trigger a las 8:00" "paso 2: Trigger Interval Days, hora 8am" \
  workflow_jq "$id" '[.nodes[] | select(.type == "n8n-nodes-base.scheduleTrigger") | .parameters.rule.interval[]?.triggerAtHour] | index(8) != null'
check "y un disparador manual para probarlo" "paso 2: Trigger manually conectado al mismo nodo" \
  workflow_jq "$id" 'any(.nodes[]; .type == "n8n-nodes-base.manualTrigger")'
check "está publicado (si no, a las 8:00 no pasa nada)" "paso 7: Publish" workflow_jq "$id" '.active'
api_reset
check "se ejecuta sin errores" "ábrelo y ejecútalo: ¿un 429? revisa los lotes y la espera (pasos 5–6)" workflow_run "$id"
check "«Pedir recibidas» trae las 3 páginas" "paso 3: paginación con pagina = {{ \$pageCount + 1 }}" node_jq 'Pedir recibidas' 'length == 3'
check "«Una por solicitud» saca las 7" "paso 4: Split Out sobre datos" node_jq 'Una por solicitud' 'length == 7'
check "no queda ninguna solicitud «recibida» en la API" "pasos 5–6" nada_recibido
check "ejecutarlo otra vez no falla (no queda nada que turnar)" "con 0 items, ningún nodo debería romperse" workflow_run "$id"
summary
