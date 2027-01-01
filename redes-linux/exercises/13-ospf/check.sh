#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "13 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 04
  pre_no_equipo router2
  pre_no_equipo pc4
  for r in rl-enlace1 rl-enlace2 rl-sede2; do pre_no_red $r; done
  pre_done
fi

title "13 · OSPF: dos sedes, dos caminos"
check "router corre ospfd" "paso 3: ¿pusiste ospfd=yes en /etc/frr/daemons antes de frrinit.sh start?" ospf_running router
check "router2 corre ospfd" "paso 3: lo mismo en router2" ospf_running router2
check "vecinos en Full por enlace1" "paso 4: mira  podman exec rl-router vtysh -c 'show ip ospf neighbor'" ospf_full router enlace1
check "vecinos en Full por enlace2" "paso 4: ¿tiene router2 la 10.99.2.2/30 en enlace2?" ospf_full router enlace2
check "enlace2 es el de respaldo (coste 100)" "paso 3: ip ospf cost 100 en la interfaz enlace2 de router.conf" ospf_cost router enlace2 100
check "router aprendió la sede 2 por OSPF, por enlace1" "paso 5: ¿está enlace1 levantado en los dos routers?  ip link set enlace1 up" \
  route_ospf router 10.20.1.0/24 enlace1
check "router2 aprendió la LAN por OSPF" "paso 5: ¿anuncia router la 10.10.0.0/16 (network … area 0)?" route_ospf router2 10.10.1.0/24 enlace1
check "pc1 llega a pc4 (sede 2)" "paso 2: ¿anunciaste la MAC nueva del router?  podman exec rl-router arping -U -c1 -I lan 10.10.1.254" can_ping pc1 10.20.1.10
check "pc4 llega a srv (DMZ)" "¿tiene pc4 ruta por defecto?  podman exec rl-pc4 ip route" can_ping pc4 10.10.2.10
summary
