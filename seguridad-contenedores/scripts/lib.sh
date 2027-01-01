#!/usr/bin/env bash
# Funciones de los check.sh de este taller.
# Uso: source "$(dirname "$0")/../../scripts/lib.sh"
# Lo común (check, title, summary, pre_mode, pre_done…) está en _shared/lib/check.sh.
source "$(dirname "${BASH_SOURCE[0]}")/../../_shared/lib/check.sh"

# Los check.sh se ejecutan desde la carpeta del taller, así las rutas (evidencias/, trabajo/) son las de la guía
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

image_exists()  { podman image exists "$1"; }
volume_exists() { podman volume exists "$1"; }

# ¿Hay al menos N GB libres en el disco donde Podman guarda imágenes y volúmenes?
free_gb() {
  local dir
  dir=$(podman info --format '{{.Store.GraphRoot}}' 2>/dev/null) || dir=$HOME
  (( $(df --output=avail -k "$dir" | tail -n 1) >= $1 * 1024 * 1024 ))
}

# ¿Es un JSON válido que tiene la clave (de primer nivel) indicada?
json_has() { python3 -c 'import json,sys; sys.exit(0 if sys.argv[2] in json.load(open(sys.argv[1])) else 1)' "$1" "$2"; }
