#!/usr/bin/env bash
# Borra lo que crearon los ejercicios del taller.  Uso: bash scripts/cleanup.sh [-y]
set -u
cd "$(dirname "$0")/.."
[[ -d lab ]] || { echo "✔ Nada que limpiar."; exit 0; }
[[ ${1:-} == -y ]] || { read -rp "¿Borrar lab/ (tu copia de Bodega y sus ramas)? [s/N] " r; [[ $r == s ]] || exit 0; }
rm -rf lab && echo "✔ lab/ borrado."
