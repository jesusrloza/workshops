#!/usr/bin/env bash
# Borra los proyectos que creaste en el taller (rust/lab/).  Uso: bash scripts/cleanup.sh [-y]
set -u
lab=$(cd "$(dirname "$0")/.." && pwd)/lab
[[ -d $lab ]] || { echo "✔ Nada que limpiar."; exit 0; }
ls "$lab"
if [[ ${1:-} != -y ]]; then
  read -rp "¿Borrar estos proyectos de $lab? [s/N] " r
  [[ $r == [sS] ]] || exit 0
fi
rm -rf "$lab" && echo "✔ Borrado $lab"
