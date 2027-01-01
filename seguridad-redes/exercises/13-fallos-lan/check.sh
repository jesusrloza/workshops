#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
# El switch es el bridge de rl-lan, en el espacio de red de Podman (rootless): ahí vive la tabla rl_switch
switch() { podman unshare --rootless-netns nft "$@"; }
if pre_mode; then
  title "13 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 12
  check "nft funciona en el espacio de red de Podman (sin sudo)" "instala nftables en tu máquina (en Ubuntu viene de serie)" \
    bash -c "$(declare -f switch); switch list tables"
  pre_done
fi

BR=$(podman network inspect rl-lan --format '{{.NetworkInterface}}' 2>/dev/null)
ROUTER=$(podman exec rl-router cat /sys/class/net/lan/address 2>/dev/null)
tabla=$(switch list table bridge rl_switch 2>/dev/null)
tiene() { grep -qF -- "$1" <<<"$tabla"; }

title "13 · Fallos en la LAN"
check "el switch tiene la tabla rl_switch" "paso 6:  podman unshare --rootless-netns nft -D LAN=… -D ROUTER=… -f exercises/13-fallos-lan/switch.nft" \
  test -n "$tabla"
check "filtra en el bridge de rl-lan ($BR)" "paso 6: LAN es lo que da  podman network inspect rl-lan --format '{{.NetworkInterface}}'" \
  tiene "meta ibrname != \"$BR\" accept"
check "inspección ARP: 10.10.1.254 solo con la MAC del router" "paso 6: ROUTER es la MAC de la interfaz lan del router ($ROUTER)" \
  tiene "arp saddr ip 10.10.1.254 arp saddr ether != $ROUTER"
check "DHCP snooping: solo el router ofrece DHCP" "paso 6: la regla de udp sport 67 con la MAC del router" \
  tiene "udp sport 67 udp dport 68 ether saddr != $ROUTER"
check "la impresora y el wifi ya no están en la LAN" "paso 7:  podman rm -f rl-impresora rl-wifi" \
  bash -c "! podman container exists rl-impresora && ! podman container exists rl-wifi"
check "pc1 sin entradas ARP fijas" "paso 7:  ip neigh del 10.10.1.254 dev eth0  en pc1" \
  bash -c "! podman exec rl-pc1 ip neigh show nud permanent | grep -q ."
check "un solo servidor DHCP en la LAN: el router" "paso 5: nmap --script broadcast-dhcp-discover desde pc1" \
  bash -c "[ \"\$(podman exec rl-pc1 nmap --script broadcast-dhcp-discover 2>/dev/null | grep 'Server Identifier' | tr -d ' |' | sort -u)\" = 'ServerIdentifier:10.10.1.254' ]"
check "pc1 llega a srv por la puerta de enlace" "paso 7" can_ping pc1 10.10.2.10
summary
