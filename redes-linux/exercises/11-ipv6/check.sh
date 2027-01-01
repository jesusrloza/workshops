#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "11 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 05
  check "pc1 con la MTU de la LAN (ejercicio 05)" "bash scripts/escenario.sh 05" mtu_is pc1 eth0 1500
  check "el router aún no tiene IPv6 global" "quedó de antes:  bash scripts/escenario.sh 05" bash -c "! podman exec rl-router ip -6 addr show scope global | grep -q inet6"
  check "aún no hay dnsmasq en el router" "quedó de antes:  podman exec rl-router pkill dnsmasq" bash -c "! podman exec rl-router pgrep dnsmasq"
  pre_done
fi

title "11 · IPv6"
check "el router tiene 2001:db8:10:1::1 en lan" "paso 3:  podman exec rl-router ip addr add 2001:db8:10:1::1/64 dev lan" has_addr6 router 2001:db8:10:1::1/64 lan
check "el router tiene 2001:db8:10:2::1 en dmz" "paso 3:  podman exec rl-router ip addr add 2001:db8:10:2::1/64 dev dmz" has_addr6 router 2001:db8:10:2::1/64 dmz
check "el router reenvía IPv6" "paso 3:  podman exec rl-router sysctl -w net.ipv6.conf.all.forwarding=1" \
  bash -c "[[ \$(podman exec rl-router cat /proc/sys/net/ipv6/conf/all/forwarding) == 1 ]]"
check "el router envía anuncios (dnsmasq con ra.conf)" "paso 4:  podman exec rl-router dnsmasq --conf-file=/etc/ra.conf" \
  bash -c "podman exec rl-router pgrep -f ra.conf"
check "pc1 tiene una dirección SLAAC en 2001:db8:10:1::/64" "paso 4: ¿activaste autoconf en pc1 antes de arrancar dnsmasq?" has_addr6 pc1 2001:db8:10:1: eth0
check "pc1 aprendió la ruta por defecto del RA" "paso 4: mira  podman exec rl-pc1 ip -6 route" default6_ra pc1
check "srv tiene 2001:db8:10:2::10" "paso 5:  podman exec rl-srv ip addr add 2001:db8:10:2::10/64 dev eth0" has_addr6 srv 2001:db8:10:2::10/64 eth0
check "pc1 llega a srv por IPv6" "¿tiene srv ruta por defecto?  podman exec rl-srv ip -6 route" can_ping pc1 2001:db8:10:2::10
check "pc1 abre la web de srv por IPv6" "paso 5: ¿está httpd en marcha en srv?" \
  bash -c "podman exec rl-pc1 curl -s --max-time 3 'http://[2001:db8:10:2::10]/' | grep -q 'Hola desde srv'"
check "la IPv4 sigue funcionando (doble pila)" "¿tocaste las rutas IPv4?" can_ping pc1 10.10.2.10
check "pc1 no tiene direcciones del RA falso del reto 4" "reto 4: deshazlo como en solution/README.md (pkill dnsmasq en pc2, ip -6 addr del y ip -6 route del en pc1)" \
  bash -c "! podman exec rl-pc1 ip -6 addr | grep -q 2001:db8:bad"
summary
