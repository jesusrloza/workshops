#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "09 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 08
  check "el router sirve DHCP (ejercicio 08)" "bash scripts/escenario.sh 08" listening router udp 67
  check "pc3 existe (ejercicio 08)" "bash scripts/escenario.sh 08" on_network pc3 rl-lan
  check "aún no hay DNS en srv" "quedó de antes:  podman exec rl-srv pkill dnsmasq" bash -c "! podman exec rl-srv pgrep dnsmasq"
  check "aún no hay DNS en el router" "bash scripts/escenario.sh 08" bash -c "! podman exec rl-router test -e /run/dnsmasq-dns.pid"
  pre_done
fi

resuelve() {  # equipo servidor nombre ip-esperada [tipo]
  podman exec "rl-$1" dig +short +time=2 +tries=1 "@$2" "$3" ${5:-A} | grep -qx "$4"
}

title "09 · DNS"
check "srv sirve DNS (UDP 53)" "paso 1:  podman exec rl-srv dnsmasq --conf-file=/etc/oficina.conf" listening srv udp 53
check "srv resuelve srv.oficina.lab → 10.10.2.10" "revisa /etc/oficina.conf en srv" resuelve pc1 10.10.2.10 srv.oficina.lab 10.10.2.10
check "srv resuelve el alias www.oficina.lab" "¿está la línea cname= en oficina.conf?" resuelve pc1 10.10.2.10 www.oficina.lab 10.10.2.10
check "srv resuelve al revés 10.10.1.10 → pc1" "¿usaste host-record=?" resuelve pc1 10.10.2.10 10.1.10.10.in-addr.arpa pc1.oficina.lab. PTR
check "web resuelve ejemplo.org → 198.51.100.80" "paso 3: arranca el dnsmasq de web" resuelve pc1 198.51.100.80 ejemplo.org 198.51.100.80
check "el router sirve DNS en la LAN (UDP 53)" "paso 4:  podman exec rl-router dnsmasq --conf-file=/etc/resolvedor.conf" \
  bash -c "podman exec rl-router ss -Hln --udp 'sport = :53' | grep -q 10.10.1.254"
check "el resolvedor reenvía oficina.lab a srv" "¿está server=/oficina.lab/10.10.2.10 en resolvedor.conf?" resuelve pc1 10.10.1.254 www.oficina.lab 10.10.2.10
check "el resolvedor reenvía lo demás a internet" "¿está server=198.51.100.80 en resolvedor.conf?" resuelve pc1 10.10.1.254 ejemplo.org 198.51.100.80
check "pc1 usa el resolvedor (/etc/resolv.conf)" "paso 6:  podman exec rl-pc1 sh -c 'echo nameserver 10.10.1.254 > /etc/resolv.conf'" \
  bash -c "podman exec rl-pc1 getent hosts srv.oficina.lab | grep -q 10.10.2.10"
check "pc1 abre la web de srv por su nombre" "paso 6" \
  bash -c "podman exec rl-pc1 curl -s --max-time 3 http://www.oficina.lab/ | grep -q 'Hola desde srv'"
check "el DHCP del ejercicio 08 sigue en marcha" "podman exec rl-router dnsmasq --conf-file=/etc/dhcp.conf" listening router udp 67
summary
