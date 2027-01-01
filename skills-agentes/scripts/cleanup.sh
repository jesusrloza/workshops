#!/usr/bin/env bash
# Borra lo que crearon los ejercicios del taller (lab/).  Uso: bash scripts/cleanup.sh [-y]
set -eu
lab="$(cd "$(dirname "$0")/.." && pwd)/lab"
[[ -d $lab ]] || { echo "✔ Nada que limpiar."; exit 0; }
if [[ ${1:-} != -y ]]; then
  read -rp "¿Borrar $lab con todo lo que hay dentro? [s/N] " r
  [[ $r == [sS] ]] || { echo "No se borró nada."; exit 1; }
fi
rm -rf "$lab"
echo "✔ Borrado lab/."
