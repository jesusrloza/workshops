#!/usr/bin/env bash
# Funciones de los check.sh de Seguridad de redes: las de Redes Linux (mismo laboratorio rl-*) y las propias.
# Uso: source "$(dirname "$0")/../../scripts/lib.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../redes-linux/scripts/lib.sh"

RL_IMAGE=localhost/rl-sec:1

pre_image() {
  check "existe la imagen de Redes Linux localhost/rl-net:1" "constrúyela:  podman build -t localhost/rl-net:1 ../redes-linux/rl-net/" image_exists localhost/rl-net:1
  check "existe la imagen $RL_IMAGE" "ejercicio 01, paso 1:  podman build -t $RL_IMAGE rl-sec/" image_exists "$RL_IMAGE"
}
# pre_oficina NN   → la oficina (con el atacante) está como al final del ejercicio NN de este taller
pre_oficina() {
  local e
  for e in pc1 pc2 pc3 router srv web atacante; do pre_equipo $e "reconstrúyela:  bash scripts/escenario.sh $1"; done
  check "pc1 llega a srv a través del router" "bash scripts/escenario.sh $1" can_ping pc1 10.10.2.10
}
