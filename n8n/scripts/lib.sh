#!/usr/bin/env bash
# Funciones de los check.sh de este taller.
# Uso: source "$(dirname "$0")/../../scripts/lib.sh"
# Lo común (check, title, summary, pre_mode, pre_done…) está en _shared/lib/check.sh.
source "$(dirname "${BASH_SOURCE[0]}")/../../_shared/lib/check.sh"

# Imagen fijada del taller
N8N_IMAGE=docker.io/n8nio/n8n:3.5.6

# Helpers de consulta (como en el taller de Podman)
image_exists()     { podman image exists "$1"; }
container_running(){ [[ "$(podman inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" == "true" ]]; }
volume_exists()    { podman volume exists "$1"; }
no_container()     { ! podman container exists "$1"; }
no_volume()        { ! podman volume exists "$1"; }

pre_port()   { check "el puerto $1 está libre" "míralo con:  ss -ltnp 'sport = :$1'  (o podman ps)" port_free "$1"; }
pre_name()   { check "no existe ya un contenedor $1" "quedó de antes:  podman rm -f $1" no_container "$1"; }
pre_volume() { check "no existe ya el volumen $1" "quedó de antes (y borrarlo borra sus datos):  podman volume rm $1" no_volume "$1"; }
pre_image()  { check "tienes la imagen $1" "podman pull $1" image_exists "$1"; }

# La CLI de n8n dentro del contenedor. El n8n que corre ya ocupa el puerto 5679 del
# task broker, así que cada orden de la CLI arranca el suyo en otro puerto.
n8n_cli() { podman exec -e N8N_RUNNERS_BROKER_PORT=5690 n8n-lab n8n "$@" 2>/dev/null; }

# ¿Existe un workflow con ese nombre? (list:workflow da "id|nombre")
workflow_exists() { n8n_cli list:workflow | grep -q "|$1\$"; }

# Ejecuta el workflow $1 (id) y comprueba que la salida lleva el texto $2
workflow_runs() { n8n_cli execute --id "$1" | grep -q -- "$2"; }

# ¿Ya hay cuenta de propietario? (si no, n8n muestra el formulario de alta)
owner_ready() {
  [[ $(curl -fsS --max-time 5 localhost:5678/rest/settings | jq -r .data.userManagement.showSetupOnFirstLoad) == false ]]
}

# Id del workflow con ese nombre (vacío si no existe)
workflow_id() { n8n_cli list:workflow | awk -F'|' -v n="$1" '$2 == n {print $1; exit}'; }

# Ejecuta el workflow $1 (id) y guarda el resultado en JSON en $RUN (los avisos de n8n se quitan)
RUN=$(mktemp); trap 'rm -f "$RUN"' EXIT
workflow_run() { n8n_cli execute --id "$1" --rawOutput | sed -n '/^{/,/^}/p' > "$RUN"; [[ $(jq -r .status "$RUN") == success ]]; }

# jq sobre la salida de un nodo de la última workflow_run: node_jq NODO FILTRO [SALIDA]
# Recibe la lista de items (.json de cada uno) de la salida SALIDA (0 por defecto).
node_jq() { jq -e --arg n "$1" "[.data.resultData.runData[\$n][0].data.main[${3:-0}][]?.json] | $2" "$RUN"; }

# Código HTTP de una petición: http_code MÉTODO URL [JSON]
http_code() { curl -s -o /dev/null -w '%{http_code}' --max-time 10 -X "$1" "$2" ${3:+-H 'Content-Type: application/json' -d "$3"}; }
network_exists()  { podman network exists "$1"; }
on_network()      { podman inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}' "$1" | grep -qw "$2"; }

# jq sobre el workflow exportado: workflow_jq ID FILTRO   (p. ej. '.active')
workflow_jq() { n8n_cli export:workflow --id="$1" | jq -e ".[0] | $2" >/dev/null; }

# La API vuelve a sus datos de partida (viven en memoria)
api_reset() {
  podman restart n8n-lab-api >/dev/null &&
    for _ in $(seq 20); do curl -fsS localhost:8080/salud >/dev/null 2>&1 && return 0; sleep 0.5; done
  return 1
}
api_total() { curl -s -H 'X-API-Key: villa-2026' "localhost:8080/api/solicitudes?$1" | jq -r .total; }

# Mailpit (06): la bandeja del laboratorio, por su API en 127.0.0.1:8025
mail_clear() { curl -s -X DELETE localhost:8025/api/v1/messages >/dev/null; }
mail_total() { curl -s localhost:8025/api/v1/messages | jq -r .total; }
mail_text_to() {   # texto del último correo enviado a $1
  local id; id=$(curl -s "localhost:8025/api/v1/search?query=to:$1" | jq -r '.messages[0].ID // empty')
  [[ -n $id ]] && curl -s "localhost:8025/api/v1/message/$id" | jq -r .Text
}

# ¿Hay alguna credencial de ese tipo? (httpHeaderAuth, smtp, postgres…)
cred_tipo() { n8n_cli export:credentials --all | jq -e --arg t "$1" 'any(.[]; .type == $t)' >/dev/null; }

# Postgres (07): SQL como el dueño de la base, salida sin adornos
db_sql() { podman exec n8n-lab-db psql -U villa -d tramites -tAc "$1" 2>/dev/null; }
