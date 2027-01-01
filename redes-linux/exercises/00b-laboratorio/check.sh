#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "00b · Antes de empezar"
  pre_podman
  pre_no_red rl-lan
  pre_no_equipo pc1
  pre_no_equipo pc2
  pre_done
fi

title "00b · El laboratorio"
check "existe la imagen localhost/rl-net:1" "paso 2:  podman build -t localhost/rl-net:1 rl-net/" image_exists localhost/rl-net:1
check "existe la red rl-lan" "paso 3:  podman network create --internal --disable-dns --ipam-driver none --label lab.workshop=redes-linux rl-lan" \
  network_exists rl-lan
check "rl-lan es interna y sin reparto de IPs" "bórrala (podman network rm rl-lan) y créala con las opciones del paso 3" \
  bash -c '[[ $(podman network inspect rl-lan --format "{{.Internal}} {{index .IPAMOptions \"driver\"}}") == "true none" ]]'
for e in pc1 pc2; do
  check "el equipo $e está encendido" "pasos 4 y 6 (si está apagado:  podman start rl-$e)" equipo_running $e
  check "$e está enchufado a rl-lan" "créalo con --network rl-lan:interface_name=eth0 (o bash scripts/equipo.sh $e rl-lan)" on_network $e rl-lan
done
check "pc1 se llama pc1 por dentro" "falta --hostname pc1 en el paso 4" bash -c '[[ $(podman exec rl-pc1 hostname) == pc1 ]]'
check "pc1 puede configurar su red (NET_ADMIN)" "falta --cap-add NET_ADMIN,NET_RAW en el paso 4" en pc1 ip link set lo up
summary
