#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "08 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 07
  check "el router tiene la wan del ejercicio 07" "bash scripts/escenario.sh 07" has_addr router 198.51.100.2/24 wan
  check "aún no hay servidor DHCP en el router" "quedó de antes:  podman exec rl-router pkill dnsmasq" bash -c "! podman exec rl-router pgrep dnsmasq"
  pre_no_equipo pc3
  pre_done
fi

ip_pc3() { podman exec rl-pc3 ip -o -4 addr show dev eth0 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -1; }
lease_pc3() {
  local ip mac; ip=$(ip_pc3); mac=$(podman exec rl-pc3 cat /sys/class/net/eth0/address)
  [[ -n $ip ]] && podman exec rl-router grep -q " $mac $ip " /var/lib/misc/dnsmasq.leases
}

title "08 · DHCP"
check "el router sirve DHCP en la LAN (UDP 67)" "paso 2:  podman exec rl-router dnsmasq --conf-file=/etc/dhcp.conf" listening router udp 67
check "pc3 existe y está en rl-lan" "paso 1:  bash scripts/equipo.sh pc3 rl-lan" on_network pc3 rl-lan
check "pc3 tiene una IP prestada por el router ($(ip_pc3))" "paso 3:  podman exec rl-pc3 udhcpc -i eth0 -f -q -n" lease_pc3
check "pc3 recibió la ruta por defecto" "¿tiene dhcp.conf la opción router? repite el paso 3" default_via pc3 10.10.1.254
check "pc3 recibió el DNS (/etc/resolv.conf)" "¿tiene dhcp.conf la opción dns-server? repite el paso 3" \
  bash -c "podman exec rl-pc3 grep -q '^nameserver 10.10.1.254' /etc/resolv.conf"
check "pc3 con la MTU de la LAN (1500)" "paso 4:  podman exec rl-pc3 ip link set eth0 mtu 1500" mtu_is pc3 eth0 1500
check "pc3 navega por la internet simulada" "¿llega pc3 al router? ip route en pc3" \
  bash -c "podman exec rl-pc3 curl -s --max-time 3 http://198.51.100.80/ | grep -q 'Bienvenido a internet'"
check "no queda el servidor DHCP falso del reto 4 en pc2" "podman exec rl-pc2 pkill dnsmasq" bash -c "! podman exec rl-pc2 pgrep dnsmasq"
summary
