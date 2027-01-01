#!/usr/bin/env bash
# Borra lo que crearon los ejercicios del taller.  Uso: bash scripts/cleanup.sh [-y]
set -u
cd "$(dirname "$0")/.."
QUE=$(ls -d lab/luciernagas lab/luciernagas-* 2>/dev/null)
[ -z "$QUE" ] && { echo "✔ Nada que limpiar."; exit 0; }
echo "Se borrará (con tu trabajo en el repo del juego):"; echo "$QUE" | sed 's/^/  /'
if [ "${1:-}" != "-y" ]; then read -rp "¿Seguir? [y/N] " r; [ "$r" = y ] || exit 1; fi
rm -rf $QUE && echo "✔ Listo: empieza de nuevo en el 01."
