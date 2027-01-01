#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
DIR=$(dirname "$0")
if pre_mode; then
  title "09 · Antes de empezar"
  for c in n8n-lab n8n-lab-api n8n-lab-mail; do
    check "$c está corriendo" "podman start $c" container_running "$c"
  done
  check "existe «Captura de ventanilla» (el 08)" "haz el 08, o: bash scripts/importa-solucion.sh 08" test -n "$(workflow_id 'Captura de ventanilla')"
  pre_done
fi

ACUSE=$(mktemp); trap 'rm -f "$RUN" "$ACUSE"' EXIT
envia()        { curl -fs -F "archivo=@$DIR/$1" localhost:5678/webhook/captura > "$ACUSE"; }
acuse_mixto()  { envia captura-con-error.csv && [[ $(grep -c '^OP-' "$ACUSE") == 3 ]] && grep -q 'rechazada: .*XYZ' "$ACUSE"; }
total_es()     { [[ $(api_total) == "$1" ]]; }
aviso_llega()  {   # un archivo sin el campo «archivo» tumba la ejecución
  curl -s -o /dev/null -F "otro=@$DIR/captura-con-error.csv" localhost:5678/webhook/captura
  for _ in $(seq 20); do
    curl -s 'localhost:8025/api/v1/search?query=to:soporte@villa-ejemplo.example' | jq -e '.messages[0].Subject | contains("Captura de ventanilla")' >/dev/null && return 0
    sleep 1
  done
  return 1
}

title "09 · Errores y robustez"
aid=$(workflow_id 'Avisar fallos')
check "existe el workflow «Avisar fallos»" "paso 1" test -n "$aid"
check "empieza con un Error Trigger y envía un correo" "paso 1: Error Trigger → Send Email" \
  workflow_jq "$aid" 'any(.nodes[]; .type == "n8n-nodes-base.errorTrigger") and any(.nodes[]; .type == "n8n-nodes-base.emailSend")'
check "«Avisar fallos» está publicado" "paso 1: si no, n8n no lo llama («is not active»)" workflow_jq "$aid" '.active == true'
cid=$(workflow_id 'Captura de ventanilla')
check "«Captura de ventanilla» usa «Avisar fallos» como Error Workflow" "paso 2: Settings → Error Workflow" \
  workflow_jq "$cid" ".settings.errorWorkflow == \"$aid\""
REG='.nodes[] | select(.name == "Registrar en la API")'
check "«Registrar en la API» sigue con la salida de error" "paso 5: Settings → On Error → Continue (using error output)" \
  workflow_jq "$cid" "$REG | .onError == \"continueErrorOutput\""
check "«Registrar en la API» no reintenta el POST" "paso 4: desactiva Retry On Fail en este nodo" workflow_jq "$cid" "$REG | .retryOnFail != true"
check "«Registrar en la API» manda una Idempotency-Key" "paso 6: Send Headers → Idempotency-Key" \
  workflow_jq "$cid" "$REG | [.parameters.headerParameters.parameters[]?.name] | index(\"Idempotency-Key\") != null"
api_reset; mail_clear
check "con una fila mala: 3 registradas y 1 rechazada en el acuse" "pasos 5: la rama de error a «Rechazada» y Merge" acuse_mixto
check "la API pasó de 12 a 15" "paso 5" total_es 15
envia captura-corregida.csv
check "al reenviar corregido solo entra la que faltaba (16)" "paso 6: la clave es la misma para la misma fila" total_es 16
envia captura-corregida.csv
check "reenviarlo otra vez no crea nada (16)" "paso 6" total_es 16
check "un fallo provocado llega por correo a soporte" "pasos 1–3: publica «Avisar fallos» y elígelo en Settings" aviso_llega
api_reset; mail_clear
summary
