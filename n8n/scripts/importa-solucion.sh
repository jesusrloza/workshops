#!/usr/bin/env bash
# Importa en n8n-lab los workflows de la solución de un ejercicio y publica los que tienen webhook u horario.
# Uso: bash scripts/importa-solucion.sh 03      Sobrescribe los workflows con el mismo id.
set -euo pipefail
cd "$(dirname "$0")/.."
dir=$(ls -d exercises/"${1:?uso: importa-solucion.sh NN}"-*/solution)
# Las credenciales primero (datos en claro; n8n las cifra al importarlas)
if [[ -f $dir/credenciales.json ]]; then
  podman cp "$dir/credenciales.json" n8n-lab:/tmp/credenciales.json
  podman exec n8n-lab n8n import:credentials --input=/tmp/credenciales.json 2>/dev/null | tail -1
fi
for f in "$dir"/*.json; do
  [[ $f == */credenciales.json ]] && continue
  podman cp "$f" n8n-lab:/tmp/solucion.json
  podman exec n8n-lab n8n import:workflow --input=/tmp/solucion.json 2>/dev/null | tail -1
  # Se publica si tiene un disparador que no sea manual (webhook, horario, errores…)
  if jq -e 'any(.nodes[]; .type == "n8n-nodes-base.webhook" or .type == "n8n-nodes-base.scheduleTrigger" or .type == "n8n-nodes-base.errorTrigger")' "$f" >/dev/null; then
    podman exec -e N8N_RUNNERS_BROKER_PORT=5690 n8n-lab n8n publish:workflow --id="$(jq -r .id "$f")" >/dev/null 2>&1
    # n8n tarda unos segundos en registrar el webhook: espera a que deje de dar 404
    jq -r '.nodes[] | select(.type == "n8n-nodes-base.webhook") | "\(.parameters.httpMethod) \(.parameters.path)"' "$f" |
      while read -r metodo ruta; do
        for _ in $(seq 60); do
          [[ $(curl -s -o /dev/null -w '%{http_code}' -X "$metodo" "localhost:5678/webhook/$ruta") != 404 ]] && break
          sleep 1
        done
      done
    echo "  publicado: $(jq -r .name "$f")"
  fi
done
