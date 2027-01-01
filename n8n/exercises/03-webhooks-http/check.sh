#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "03 · Antes de empezar"
  check "n8n-lab está corriendo" "podman start n8n-lab (o haz el 01)" container_running n8n-lab
  pre_port 8080
  pre_name n8n-lab-api
  check "no existe ya la red n8n-lab-red" "quedó de antes:  podman network rm -f n8n-lab-red" bash -c '! podman network exists n8n-lab-red'
  pre_done
fi

W=localhost:5678/webhook
folio_404()    { [[ $(http_code GET "$W/folio?folio=OP-2026-9999") == 404 ]] && curl -s "$W/folio?folio=OP-2026-9999" | grep -q "No existe el folio"; }
sin_folio()    { [[ $(http_code GET "$W/folio") == 400 ]] && ! curl -s "$W/folio" | grep -q ciudadano; }
faltan_datos() { [[ $(http_code POST "$W/solicitudes" '{"nombre":"Prueba"}') == 422 ]]; }
title "03 · Webhooks y HTTP"
check "existe la red n8n-lab-red" "paso 1" network_exists n8n-lab-red
check "n8n-lab-api está corriendo en esa red" "paso 1" on_network n8n-lab-api n8n-lab-red
check "n8n-lab está en esa red" "paso 2: recrea n8n-lab con --network n8n-lab-red" on_network n8n-lab n8n-lab-red
check "n8n llega a la API por su nombre" "paso 2" \
  bash -c "podman exec n8n-lab wget -qO- http://n8n-lab-api:8080/salud | grep -q ok"
check "GET /webhook/folio?folio=OP-2026-0002 da su estado" "pasos 3–5: ¿publicaste «Consultar folio»?" \
  bash -c "curl -s '$W/folio?folio=OP-2026-0002' | jq -e '.estado == \"turnada\"'"
check "un folio que no existe da 404" "paso 5: Never Error y Response Code {{ \$json.statusCode }}" \
  folio_404
check "sin folio da 400 y no la lista entera" "paso 6: ¿Folio válido? con la expresión regular" \
  sin_folio
check "POST /webhook/solicitudes registra y da el folio (201)" "paso 7: ¿publicaste «Recibir solicitud»?" \
  bash -c "r=\$(curl -s -w ' %{http_code}' -X POST $W/solicitudes -H 'Content-Type: application/json' -d '{\"nombre\":\"Prueba Check\",\"colonia\":\"Centro\",\"tipo\":\"Bache\",\"area\":\"OBR\"}'); [[ \$r == *' 201' ]] && f=\$(jq -r .folio <<<\"\${r% *}\") && curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes/\$f | grep -q 'Prueba Check'"
check "sin datos completos da 422" "paso 7: ¿Datos completos? → Responder faltan datos" \
  faltan_datos
summary
