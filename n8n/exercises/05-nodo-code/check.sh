#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "05 · Antes de empezar"
  check "n8n-lab está corriendo" "podman start n8n-lab-api n8n-lab (o haz el 03)" container_running n8n-lab
  check "n8n-lab-api está corriendo" "podman start n8n-lab-api" container_running n8n-lab-api
  check "la API da los días inhábiles" "podman restart n8n-lab-api: carga la versión nueva de lab/api" \
    bash -c "curl -fsS -H 'X-API-Key: villa-2026' localhost:8080/api/dias-inhabiles | grep -q Navidad"
  pre_done
fi

# Calculados aparte (en Python) con los datos de partida de lab/api/datos.json
ESPERADO='{"OP-2026-0001":"2026-12-22","OP-2026-0002":"2026-12-08","OP-2026-0003":"2026-12-16","OP-2026-0004":"2026-12-16","OP-2026-0005":"2026-12-10","OP-2026-0006":"2027-01-06","OP-2026-0007":"2026-12-29","OP-2026-0008":"2026-12-18","OP-2026-0009":"2026-12-11","OP-2026-0010":"2026-12-18","OP-2026-0011":"2027-01-04","OP-2026-0012":"2027-01-11"}'
vence() { node_jq 'Calcular vencimiento' "map(select(.folio == \"$1\") | .vence) == [\"$2\"]"; }

title "05 · El nodo Code"
id=$(workflow_id 'Calcular vencimientos')
check "existe el workflow «Calcular vencimientos»" "paso 2" test -n "$id"
check "«Calcular vencimiento» es un nodo Code" "paso 5" \
  workflow_jq "$id" 'any(.nodes[]; .name == "Calcular vencimiento" and .type == "n8n-nodes-base.code")'
api_reset   # el check del 03 añade solicitudes: se vuelve a las 12 de partida
check "se ejecuta sin errores" "ábrelo y ejecútalo: el nodo en rojo te dice la línea que falla" workflow_run "$id"
check "las peticiones se hacen una sola vez (12 solicitudes, no 300)" "paso 4: Execute Once en Settings" \
  node_jq 'Una por solicitud' 'length == 12'
check "un plazo corto entre semana: OP-2026-0002 vence el 2026-12-08" "paso 5: suma días, sin contar sábados ni domingos" vence OP-2026-0002 2026-12-08
check "salta días inhábiles: OP-2026-0006 vence el 2027-01-06" "paso 5: ¿usas los días de «Pedir días inhábiles»?" vence OP-2026-0006 2027-01-06
check "las 12 fechas son correctas" "compara tu salida con la tabla del paso 6" \
  node_jq 'Calcular vencimiento' "(map({(.folio): .vence}) | add) == $ESPERADO"
summary
