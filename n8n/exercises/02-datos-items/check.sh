#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "02 · Antes de empezar"
  check "n8n-lab está corriendo" "podman start n8n-lab (o haz el 01)" container_running n8n-lab
  check "n8n está listo" "espera: until curl -fsS localhost:5678/healthz/readiness; do sleep 2; done" \
    http_contains localhost:5678/healthz/readiness '"ok"'
  pre_done
fi

title "02 · Datos e items"
id=$(workflow_id 'Clasificar solicitudes')
check "existe el workflow «Clasificar solicitudes»" "paso 2: ¿lo guardaste con ese nombre?" test -n "$id"
check "se ejecuta sin errores" "ábrelo en el editor y ejecútalo: el nodo en rojo te dice qué falla" workflow_run "$id"
check "«Una por item» saca 6 items" "paso 4: Split Out sobre el campo solicitudes" node_jq 'Una por item' 'length == 6'
check "«Datos útiles» saca nombre desde ciudadano.nombre" "paso 5: arrastra ciudadano → nombre a un campo nombre" \
  node_jq 'Datos útiles' '.[0].nombre == "Rosa Aguilar"'
check "«Datos útiles» arma el resumen con una expresión" "paso 5: {{ \$json.folio }} · {{ \$json.tipo }} · …" \
  node_jq 'Datos útiles' '.[0].resumen == "OP-2026-0021 · Fuga de agua · El Mirador"'
check "«¿Es urgente?» deja 3 items en true" "paso 6: prioridad igual a alta" node_jq '¿Es urgente?' 'length == 3' 0
check "y 3 en false" "paso 6" node_jq '¿Es urgente?' 'length == 3' 1
check "«Juntar» vuelve a tener los 6" "paso 8: Merge con las dos ramas, una en cada entrada" node_jq 'Juntar' 'length == 6'
check "«Contar por semáforo»: rojo 3, verde 3" "paso 9: Summarize, count de folio, dividido por semaforo" \
  node_jq 'Contar por semáforo' 'map({(.semaforo): .count_folio}) | add == {"rojo": 3, "verde": 3}'
summary
