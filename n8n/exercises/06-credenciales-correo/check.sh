#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "06 · Antes de empezar"
  check "n8n-lab está corriendo" "podman start n8n-lab-api n8n-lab (o haz el 03)" container_running n8n-lab
  check "n8n-lab-api está corriendo" "podman start n8n-lab-api" container_running n8n-lab-api
  pre_port 8025
  pre_name n8n-lab-mail
  pre_image docker.io/axllent/mailpit:v1.35.0
  pre_done
fi

sin_clave()      { ! n8n_cli export:workflow --id="$id" | grep -q villa-2026; }
cinco_correos()  { [[ $(mail_total) == 5 ]]; }
aviso_agua()     { mail_text_to agua@villa-ejemplo.example | grep -q OP-2026-0005 && mail_text_to agua@villa-ejemplo.example | grep -q OP-2026-0009; }

title "06 · Credenciales y correo"
check "n8n-lab-mail (Mailpit) está corriendo en n8n-lab-red" "paso 1" on_network n8n-lab-mail n8n-lab-red
check "hay una credencial Header Auth para la API" "paso 2" cred_tipo httpHeaderAuth
check "hay una credencial SMTP para el correo" "paso 3" cred_tipo smtp
id=$(workflow_id 'Aviso diario a las áreas')
check "existe el workflow «Aviso diario a las áreas»" "paso 4" test -n "$id"
check "las peticiones a la API usan la credencial" "paso 4: Authentication → Generic Credential Type → Header Auth" \
  workflow_jq "$id" '[.nodes[] | select(.type == "n8n-nodes-base.httpRequest")] | length > 0 and all(.credentials.httpHeaderAuth != null)'
check "la clave villa-2026 ya no aparece en el workflow" "quita la cabecera X-API-Key escrita a mano" sin_clave
api_reset; mail_clear   # datos de partida y bandeja vacía
check "se ejecuta sin errores" "ábrelo y ejecútalo: el nodo en rojo te dice qué falla" workflow_run "$id"
check "llegan 5 correos, uno por área con pendientes" "pasos 5–7: Summarize por area y Merge con las áreas" cinco_correos
check "el de Agua Potable lista sus dos folios" "paso 6: concatenar las líneas con New Line" aviso_agua
summary
