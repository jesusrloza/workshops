#!/usr/bin/env bash
# Borra lo que crearon los ejercicios del taller (solo recursos sc-* y las carpetas trabajo/ y evidencias/).
# Uso: bash scripts/cleanup.sh          -> pregunta antes de borrar
#      bash scripts/cleanup.sh -y       -> sin preguntar
#      bash scripts/cleanup.sh --cache  -> además borra el volumen sc-cache (las bases de datos: ~6 GB, hay que volver a descargarlas)
set -u
cd "$(dirname "$0")/.." || exit 1
YES=0; CACHE=0
for a in "$@"; do
  case $a in -y|--yes) YES=1 ;; --cache) CACHE=1 ;; esac
done

echo "Se va a borrar:"
podman ps -a --format '  contenedor {{.Names}}' --filter name='^sc-'
podman images --format '  imagen {{.Repository}}:{{.Tag}}' --filter reference='localhost/sc-*'
ls -d trabajo evidencias 2>/dev/null | sed 's/^/  carpeta /'
(( CACHE )) && echo "  volumen sc-cache"
if (( ! YES )); then
  read -rp "¿Continuar? [s/N] " r
  [[ $r =~ ^[sSyY]$ ]] || { echo "Cancelado."; exit 0; }
fi

podman ps -aq --filter name='^sc-' | xargs -r podman rm -f
podman images -q --filter reference='localhost/sc-*' | sort -u | xargs -r podman rmi -f
rm -rf trabajo evidencias
(( CACHE )) && podman volume rm -f sc-cache
echo "✔ Limpieza terminada."
