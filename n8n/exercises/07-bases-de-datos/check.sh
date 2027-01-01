#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "07 · Antes de empezar"
  check "n8n-lab está corriendo" "podman start n8n-lab-api n8n-lab (o haz el 03)" container_running n8n-lab
  check "n8n-lab-api está corriendo" "podman start n8n-lab-api" container_running n8n-lab-api
  pre_name n8n-lab-db
  pre_volume n8n-lab-db-datos
  pre_image docker.io/library/postgres:17.12-alpine
  pre_done
fi

PATCH='{"estado":"turnada"}'
priv()        { [[ $(db_sql "SELECT has_table_privilege('n8n_app', 'solicitudes', '$1')") == "$2" ]]; }
filas()       { [[ $(db_sql 'SELECT count(*) FROM solicitudes') == "$1" ]]; }
estado_de()   { [[ $(db_sql "SELECT estado FROM solicitudes WHERE folio = '$1'") == "$2" ]]; }
turna_0012()  { curl -fs -X PATCH -H 'X-API-Key: villa-2026' -H 'Content-Type: application/json' -d "$PATCH" localhost:8080/api/solicitudes/OP-2026-0012 >/dev/null; }
resumen_agu() { curl -fs 'localhost:5678/webhook/resumen?area=AGU' | jq -e 'any(.[]; .estado == "recibida" and .total == 2)' >/dev/null; }
sin_inyeccion() {   # el ataque de la guía no debe cambiar ningún estado
  local antes; antes=$(db_sql "SELECT count(*) FROM solicitudes WHERE estado = 'atendida'")
  curl -s -G localhost:5678/webhook/resumen --data-urlencode "area=X' GROUP BY estado; UPDATE solicitudes SET estado = 'atendida'; --" >/dev/null
  [[ $(db_sql "SELECT count(*) FROM solicitudes WHERE estado = 'atendida'") == "$antes" ]]
}

title "07 · Bases de datos"
check "n8n-lab-db (Postgres) está corriendo en n8n-lab-red" "paso 1" on_network n8n-lab-db n8n-lab-red
check "existe la tabla solicitudes" "paso 2: carga esquema.sql" test "$(db_sql "SELECT to_regclass('solicitudes')")" = solicitudes
check "n8n_app puede insertar y actualizar" "paso 2: el GRANT de esquema.sql" priv 'INSERT, UPDATE' t
check "n8n_app no puede borrar" "quita DELETE de sus permisos:  REVOKE DELETE ON solicitudes FROM n8n_app" priv DELETE f
check "hay una credencial de Postgres" "paso 3" cred_tipo postgres
id=$(workflow_id 'Sincronizar solicitudes')
check "existe el workflow «Sincronizar solicitudes»" "paso 4" test -n "$id"
check "guarda con Insert or Update por folio" "paso 5: Operation → Insert or Update, columna folio" \
  workflow_jq "$id" 'any(.nodes[]; .type == "n8n-nodes-base.postgres" and .parameters.operation == "upsert")'
api_reset; db_sql 'TRUNCATE solicitudes' >/dev/null   # datos de partida y tabla vacía
check "la primera sincronización termina sin errores" "ábrelo y ejecútalo: el nodo en rojo te dice qué falla" workflow_run "$id"
check "la tabla tiene las 12 solicitudes" "paso 4: Split Out sobre datos y por_pagina = 50" filas 12
check "la segunda también, sin duplicar" "paso 5: el upsert no choca con la clave" workflow_run "$id"
check "siguen siendo 12" "paso 5" filas 12
turna_0012; workflow_run "$id" >/dev/null
check "un cambio en la API llega a la base" "paso 5: el upsert actualiza las columnas que no son la clave" estado_de OP-2026-0012 turnada
rid=$(workflow_id 'Resumen por área')
check "existe el workflow «Resumen por área»" "paso 6" test -n "$rid"
check "GET /webhook/resumen?area=AGU responde el conteo" "paso 6: publícalo; Respond → When Last Node Finishes, All Entries" resumen_agu
check "la consulta usa parámetros: la inyección no cambia nada" "paso 7: WHERE area = \$1 y Query Parameters" sin_inyeccion
api_reset; workflow_run "$id" >/dev/null   # la base, otra vez como la API
summary
