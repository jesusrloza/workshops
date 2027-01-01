#!/usr/bin/env bash
# Borra TODO lo que crearon los ejercicios: equipos (contenedores rl-*) y redes (rl-*) del taller.
# Uso: bash scripts/cleanup.sh          -> pregunta antes de borrar
#      bash scripts/cleanup.sh -y       -> sin preguntar
#      bash scripts/cleanup.sh --images -> además borra la imagen localhost/rl-net:1
set -u
L=lab.workshop=redes-linux; YES=0; IMAGES=0
for a in "$@"; do case $a in -y|--yes) YES=1 ;; --images) IMAGES=1 ;; esac; done
eqs=$( { podman ps -a --format '{{.Names}}' --filter label=$L; podman ps -a --format '{{.Names}}' --filter name='^rl-'; } | sort -u)
nets=$( { podman network ls --format '{{.Name}}' --filter label=$L; podman network ls --format '{{.Name}}' --filter name='^rl-'; } | sort -u)
echo "Se van a borrar:"
echo "  Equipos: ${eqs//$'\n'/ }"; echo "  Redes:   ${nets//$'\n'/ }"
(( IMAGES )) && echo "  Imagen:  localhost/rl-net:1"
if (( ! YES )); then
  read -rp "¿Continuar? [s/N] " r
  [[ $r =~ ^[sSyY]$ ]] || { echo "Cancelado."; exit 0; }
fi
# El aviso "rootless netns: kill network process: permission denied" es inofensivo (ver troubleshooting)
[[ -n $eqs ]] && podman rm -f $eqs >/dev/null 2>&1
[[ -n $nets ]] && podman network rm -f $nets >/dev/null 2>&1
(( IMAGES )) && podman rmi -f localhost/rl-net:1 >/dev/null 2>&1
echo "✔ Limpieza terminada."
