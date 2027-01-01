#!/usr/bin/env bash
# Borra los equipos y redes del laboratorio (rl-*), los mismos que en Redes Linux.
# Uso: bash scripts/cleanup.sh [-y] [--images]   (--images: también borra localhost/rl-sec:1 y localhost/rl-net:1)
bash "$(dirname "$0")/../../redes-linux/scripts/cleanup.sh" "$@" || exit
# El «switch» del 13 vive en el espacio de red de Podman, no en un equipo: se borra aparte
podman unshare --rootless-netns nft delete table bridge rl_switch >/dev/null 2>&1
[[ " $* " == *" --images "* ]] && podman rmi -f localhost/rl-sec:1 >/dev/null 2>&1
exit 0
