#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "03 · Antes de empezar"
  pre_podman
  pre_image
  pre_no_red rl-lan
  for e in pc1 pc2 pc3; do pre_no_equipo $e; done
  pre_done
fi

title "03 · Capa 2"
for e in pc1 pc2; do
  check "$e está encendido y en rl-lan" "paso 1:  bash scripts/equipo.sh $e rl-lan" on_network $e rl-lan
done
check "pc1 tiene 10.10.1.10/24" "paso 3:  podman exec rl-pc1 ip addr add 10.10.1.10/24 dev eth0" has_addr pc1 10.10.1.10/24 eth0
check "pc2 tiene 10.10.1.20/24 (con /24, no /30)" "paso 8, al final: del la /30 y add la /24" has_addr pc2 10.10.1.20/24 eth0
check "pc1 llega a pc2 (ping)" "¿están los dos en la misma red? mira  bash scripts/topologia.sh" can_ping pc1 10.10.1.20
check "pc1 tiene la MAC de pc2 en su tabla de vecinos" "paso 5: haz un ping y mira  podman exec rl-pc1 ip neigh" neigh_has pc1 10.10.1.20
check "la captura del paso 6 tiene la pregunta ARP" "paso 6: tcpdump en pc2 escribiendo /tmp/arp.pcap, y después el ping" \
  bash -c "podman exec rl-pc2 tcpdump -nr /tmp/arp.pcap 2>/dev/null | grep -q 'who-has 10.10.1.20'"
check "… y la respuesta de pc2" "repite el paso 6 (borra antes la tabla de vecinos de pc1)" \
  bash -c "podman exec rl-pc2 tcpdump -nr /tmp/arp.pcap 2>/dev/null | grep -q '10.10.1.20 is-at'"
check "ya no queda pc3" "final del paso 7:  podman rm -f rl-pc3" no_container rl-pc3
summary
