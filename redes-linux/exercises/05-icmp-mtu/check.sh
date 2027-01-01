#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "05 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 04
  pre_done
fi

title "05 · ICMP y MTU"
check "LAN a 1500: pc1 eth0" "paso 4:  podman exec rl-pc1 ip link set eth0 mtu 1500" mtu_is pc1 eth0 1500
check "LAN a 1500: pc2 eth0" "paso 4:  podman exec rl-pc2 ip link set eth0 mtu 1500" mtu_is pc2 eth0 1500
check "LAN a 1500: router lan" "paso 4:  podman exec rl-router ip link set lan mtu 1500" mtu_is router lan 1500
check "DMZ a 1400: router dmz" "paso 4:  podman exec rl-router ip link set dmz mtu 1400" mtu_is router dmz 1400
check "DMZ a 1400: srv eth0 (los dos extremos iguales)" "paso 4:  podman exec rl-srv ip link set eth0 mtu 1400" mtu_is srv eth0 1400
check "el router ya no tiene la tabla 'filtro' (paso 6)" "podman exec rl-router nft delete table ip filtro" no_nft_table router filtro
check "un ping de 1400 bytes con DF llega a srv" "¿coinciden las MTU de los dos extremos de la DMZ?" \
  en pc1 ping -c1 -W2 -M do -s 1372 10.10.2.10
check "con 1500 bytes, el router avisa: Frag needed (mtu = 1400)" "¿filtras ICMP en el router? nft list ruleset" \
  bash -c "podman exec rl-pc1 ip route flush cache; podman exec rl-pc1 ping -c1 -W2 -M do -s 1472 10.10.2.10 | grep -q 'mtu = 1400'"
summary
