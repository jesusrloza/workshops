#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "04 · Antes de empezar"
  pre_podman
  pre_image
  for e in pc1 pc2; do pre_equipo $e "haz el 03, o reconstrúyelo:  bash scripts/escenario.sh 03"; done
  check "pc1 tiene 10.10.1.10/24" "bash scripts/escenario.sh 03" has_addr pc1 10.10.1.10/24 eth0
  pre_no_red rl-dmz
  pre_no_equipo srv
  pre_no_equipo router
  pre_done
fi

title "04 · Un router entre dos redes"
check "srv está en rl-dmz con 10.10.2.10/24" "paso 1" has_addr srv 10.10.2.10/24 eth0
check "router: lan = 10.10.1.254/24" "paso 2" has_addr router 10.10.1.254/24 lan
check "router: dmz = 10.10.2.254/24" "paso 2" has_addr router 10.10.2.254/24 dmz
check "el router reenvía (ip_forward=1)" "paso 5:  podman exec rl-router sysctl -w net.ipv4.ip_forward=1" forwarding_on router
check "pc1 sale por el router" "paso 3:  ip route add default via 10.10.1.254" default_via pc1 10.10.1.254
check "srv vuelve por el router" "paso 6:  ip route add default via 10.10.2.254" default_via srv 10.10.2.254
check "pc1 llega a srv" "repasa ida (paso 3), reenvío (paso 5) y vuelta (paso 6)" can_ping pc1 10.10.2.10
check "… atravesando un router (TTL 63)" "¿el ping va por el router? traceroute -n 10.10.2.10" ttl_is pc1 10.10.2.10 63
check "pc2 llega a srv con una ruta concreta" "paso 8:  ip route add 10.10.2.0/24 via 10.10.1.254" \
  bash -c "podman exec rl-pc2 ip route show 10.10.2.0/24 | grep -q 'via 10.10.1.254' && podman exec rl-pc2 ping -c1 -W2 10.10.2.10"
summary
