#!/usr/bin/env bash
# Borra lo que crearon los ejercicios del taller (contenedores y volúmenes n8n-lab-*).
# Uso: bash scripts/cleanup.sh [-y]      La imagen de n8n y el volumen con los modelos de IA (n8n-lab-ollama, el 10)
# se quedan: volver a bajarlos tarda. Para borrar los modelos: podman volume rm n8n-lab-ollama
set -u
cd "$(dirname "$0")/.."
ctrs=$(podman ps -a --format '{{.Names}}' | grep '^n8n-lab' || true)
vols=$(podman volume ls --format '{{.Name}}' | grep '^n8n-lab' | grep -vx n8n-lab-ollama || true)
nets=$(podman network ls --format '{{.Name}}' | grep '^n8n-lab' || true)
if [[ -z $ctrs$vols$nets ]]; then echo "✔ Nada que limpiar."; exit 0; fi
echo "Se borrarán:"; for x in $ctrs; do echo "  contenedor $x"; done; for x in $vols; do echo "  volumen    $x  (con sus workflows y credenciales)"; done; for x in $nets; do echo "  red        $x"; done
if [[ ${1:-} != -y ]]; then read -rp "¿Seguro? [s/N] " r; [[ $r == [sS] ]] || exit 1; fi
[[ -n $ctrs ]] && podman rm -f $ctrs >/dev/null
[[ -n $vols ]] && podman volume rm $vols >/dev/null
[[ -n $nets ]] && podman network rm $nets >/dev/null
rm -f exercises/*/*-exportado.json
echo "✔ Listo."
