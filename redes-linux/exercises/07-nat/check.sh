#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "07 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 06
  check "srv sirve su web (ejercicio 06)" "bash scripts/escenario.sh 06" listening srv tcp 80
  pre_no_red rl-isp
  pre_no_equipo web
  pre_done
fi

title "07 · NAT"
check "router: wan = 198.51.100.2/24" "paso 1: recrea el router con rl-isp:wan y ponle la IP" has_addr router 198.51.100.2/24 wan
check "router: lan y dmz como antes" "paso 1: ip addr add … dev lan / dmz" \
  bash -c "podman exec rl-router ip -o -4 addr | grep -q 'lan .*10.10.1.254/24' && podman exec rl-router ip -o -4 addr | grep -q 'dmz .*10.10.2.254/24'"
check "router: MTU de la DMZ a 1400 (ejercicio 05)" "paso 1:  ip link set dmz mtu 1400" mtu_is router dmz 1400
check "el router reenvía (ip_forward=1)" "paso 1:  sysctl -w net.ipv4.ip_forward=1" forwarding_on router
check "web tiene 198.51.100.80/24 y sirve su página" "paso 2" \
  bash -c "podman exec rl-web ip -o -4 addr | grep -q 198.51.100.80/24 && podman exec rl-web ss -Hltn 'sport = :80' | grep -q ."
check "web no tiene ruta hacia la oficina (como en internet)" "paso 7, al final:  podman exec rl-web ip route del 10.10.0.0/16 via 198.51.100.2" \
  bash -c "! podman exec rl-web ip route get 10.10.1.10"
check "el router hace masquerade por wan" "paso 4:  nft add rule ip nat postrouting oifname wan masquerade" \
  bash -c "podman exec rl-router nft list table ip nat | grep -q 'oifname \"wan\" masquerade'"
check "pc1 navega por la internet simulada (gracias al NAT)" "¿llega pc1 al router? ¿hiciste el ARP gratuito del paso 1?" \
  bash -c "podman exec rl-pc1 curl -s --max-time 3 http://198.51.100.80/ | grep -q 'Bienvenido a internet'"
check "desde internet, 198.51.100.2:80 lleva a la web de srv (DNAT)" "paso 6:  nft add rule ip nat prerouting iifname wan tcp dport 80 dnat to 10.10.2.10" \
  bash -c "podman exec rl-web curl -s --max-time 3 http://198.51.100.2/ | grep -q 'Hola desde srv'"
check "la captura del paso 4 muestra la IP del router como origen" "repite el paso 4 con la captura en web (/tmp/con-nat.pcap)" \
  bash -c "podman exec rl-web tcpdump -nr /tmp/con-nat.pcap 2>/dev/null | grep -q '198.51.100.2 > 198.51.100.80'"
summary
