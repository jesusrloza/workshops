#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "15 · Antes de empezar"
  pre_podman
  pre_image
  for e in pc1 router srv web; do pre_equipo $e "bash scripts/escenario.sh sede1"; done
  check "router corre OSPF y tiene los enlaces" "bash scripts/escenario.sh sede1" \
    bash -c "podman exec rl-router pgrep -f ospfd && podman exec rl-router ip -o addr show enlace2"
  check "pc1 resuelve y abre www.oficina.lab" "bash scripts/escenario.sh sede1" \
    bash -c "podman exec rl-pc1 curl -s --max-time 3 http://www.oficina.lab/ | grep -q 'Hola desde srv'"
  pre_no_red rl-sede2
  for e in router2 pc4 pc5; do pre_no_equipo $e; done
  pre_done
fi

ip_pc5() { podman exec rl-pc5 ip -o -4 addr show dev eth0 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -1; }
lease_pc5() {  # la IP de pc5 está en el pool y router2 la tiene anotada como préstamo
  local ip mac; ip=$(ip_pc5); mac=$(podman exec rl-pc5 cat /sys/class/net/eth0/address)
  [[ $ip =~ ^10\.20\.1\.(1[0-4][0-9]|150)$ ]] && podman exec rl-router2 grep -q " $mac $ip " /var/lib/misc/dnsmasq.leases
}
# resuelve EQUIPO NOMBRE IP → con el DNS que tenga en /etc/resolv.conf
resuelve() { podman exec "rl-$1" getent hosts "$2" | grep -qw "$3"; }
web_de() { podman exec "rl-$1" curl -s --max-time 3 "$2" | grep -q "$3"; }

title "15 · Reto: la sede 2"
echo "Cables y direcciones"
check "router2 en rl-sede2, rl-enlace1, rl-enlace2 y rl-isp" "equipo.sh --frr router2 rl-sede2:sede2 rl-enlace1:enlace1 rl-enlace2:enlace2 rl-isp:wan" \
  bash -c "for n in rl-sede2 rl-enlace1 rl-enlace2 rl-isp; do podman inspect -f '{{json .NetworkSettings.Networks}}' rl-router2 | grep -q \"\\\"\$n\\\"\" || exit 1; done"
check "router2: sede2 10.20.1.254/24" "ip addr add … dev sede2" has_addr router2 10.20.1.254/24 sede2
check "router2: enlace1 10.99.1.2/30 y enlace2 10.99.2.2/30" "como en el ejercicio 13" \
  bash -c "podman exec rl-router2 ip -o -4 addr | grep -q 'enlace1 .*10.99.1.2/30' && podman exec rl-router2 ip -o -4 addr | grep -q 'enlace2 .*10.99.2.2/30'"
check "router2: wan 198.51.100.3/24" "la línea propia de la sede 2" has_addr router2 198.51.100.3/24 wan
check "router2 reenvía (ip_forward=1)" "sysctl -w net.ipv4.ip_forward=1" forwarding_on router2
echo "OSPF"
check "vecinos en Full por enlace1 y enlace2" "¿ospfd=yes en /etc/frr/daemons? ¿hello y dead iguales que en router?" \
  bash -c "podman exec rl-router vtysh -c 'show ip ospf neighbor' | grep -q 'Full.* enlace1:' && podman exec rl-router vtysh -c 'show ip ospf neighbor' | grep -q 'Full.* enlace2:'"
check "enlace2 es de respaldo también desde router2 (coste 100)" "ip ospf cost 100 en enlace2" ospf_cost router2 enlace2 100
check "router aprende la sede 2 por OSPF, por enlace1" "¿anuncia router2 la 10.20.0.0/16?" route_ospf router 10.20.1.0/24 enlace1
check "router2 aprende la DMZ por OSPF, por enlace1" "¿está la red de enlace1 en router ospf?" route_ospf router2 10.10.2.0/24 enlace1
echo "DHCP"
check "pc5 tiene una IP del pool prestada por router2 ($(ip_pc5))" "dhcp-range 10.20.1.100–150; en pc5:  udhcpc -i eth0 -f -q -n" lease_pc5
check "pc5 recibió la ruta por defecto (10.20.1.254)" "dhcp-option=option:router" default_via pc5 10.20.1.254
check "pc5 recibió el DNS (10.20.1.254)" "dhcp-option=option:dns-server" \
  bash -c "podman exec rl-pc5 grep -q '^nameserver 10.20.1.254' /etc/resolv.conf"
echo "DNS (desde pc5, con su resolvedor)"
check "pc4.sede2.oficina.lab → 10.20.1.10 (lo responde router2)" "local=/sede2.oficina.lab/ y host-record" resuelve pc5 pc4.sede2.oficina.lab 10.20.1.10
check "www.oficina.lab → 10.10.2.10 (lo pregunta a srv)" "server=/oficina.lab/10.10.2.10" resuelve pc5 www.oficina.lab 10.10.2.10
check "ejemplo.org → 198.51.100.80 (lo pregunta a internet)" "server=198.51.100.80" resuelve pc5 ejemplo.org 198.51.100.80
echo "NAT"
check "router2 hace masquerade solo por wan" "nft add rule ip nat postrouting oifname wan masquerade" \
  bash -c "podman exec rl-router2 nft list table ip nat | grep -q 'oifname \"wan\" masquerade'"
check "web no tiene ruta hacia la sede 2 (como en internet)" "no toques web:  podman exec rl-web ip route del 10.20.0.0/16" \
  bash -c "! podman exec rl-web ip route get 10.20.1.10"
echo "Matriz de conectividad"
check "pc5 → pc4 (misma sede)" "¿están los dos en rl-sede2 con su IP?" can_ping pc5 10.20.1.10
check "pc1 → pc5 (sede 1 → sede 2)" "¿tiene pc5 la ruta por defecto?" bash -c "podman exec rl-pc1 ping -c1 -W2 $(ip_pc5)"
check "pc4 → srv (sede 2 → DMZ)" "¿tiene pc4 ruta por defecto?" can_ping pc4 10.10.2.10
check "pc4 abre http://www.oficina.lab/ (DNS y enlace)" "¿tiene pc4 nameserver 10.20.1.254?" web_de pc4 http://www.oficina.lab/ 'Hola desde srv'
check "pc5 abre http://ejemplo.org/ (DNS y NAT por la línea propia)" "¿masquerade por wan en router2?" web_de pc5 http://ejemplo.org/ 'Bienvenido a internet'
summary "🎉 ¡Sede 2 en marcha! Has terminado Redes Linux."
