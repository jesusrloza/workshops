#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
hechas="$(dirname "$0")/.averias"
if pre_mode; then
  title "14 · Antes de empezar"
  pre_podman
  pre_image
  for e in router router2 pc1 pc4 srv; do pre_equipo $e "haz el 13, o reconstrúyelo:  bash scripts/escenario.sh 13"; done
  check "OSPF: router aprendió la sede 2 por enlace1" "bash scripts/escenario.sh 13" route_ospf router 10.20.1.0/24 enlace1
  check "pc1 llega a pc4" "bash scripts/escenario.sh 13" can_ping pc1 10.20.1.10
  rm -f "$hechas"
  pre_done
fi

no_netem() { ! en "$1" tc qdisc show dev enlace1 | grep -q netem; }
practicada() { grep -qx "$1" "$hechas" 2>/dev/null; }

title "14 · Rendimiento y diagnóstico"
check "pc1 con MTU 1500" "paso 1:  podman exec rl-pc1 ip link set eth0 mtu 1500" mtu_is pc1 eth0 1500
check "pc4 con MTU 1500" "paso 1:  podman exec rl-pc4 ip link set eth0 mtu 1500" mtu_is pc4 eth0 1500
check "iperf3 escucha en pc4" "paso 1:  podman exec rl-pc4 iperf3 -s -D" listening pc4 tcp 5201
check "enlace1 sin netem en router" "paso 4:  podman exec rl-router tc qdisc del dev enlace1 root" no_netem router
check "enlace1 sin netem en router2" "paso 4:  podman exec rl-router2 tc qdisc del dev enlace1 root" no_netem router2
for n in 1 2 3 4 5; do
  check "practicaste la avería $n" "bash exercises/14-diagnostico/averia.sh $n, y arréglala" practicada $n
done
check "la eth0 de pc4 está levantada" "avería 1: ip -br link" bash -c "podman exec rl-pc4 ip -br link show eth0 | grep -qw UP"
check "pc4 tiene ruta por defecto por router2" "avería 1 o 2: ip route" default_via pc4 10.20.1.254
check "router2 reenvía" "avería 3: sysctl net.ipv4.ip_forward" forwarding_on router2
check "router aprendió la sede 2 por OSPF" "avería 5: vtysh -c 'show running-config' en router2" route_ospf router 10.20.1.0/24 enlace1
check "srv no filtra la web" "avería 4: nft list ruleset en srv" no_nft_table srv filtro
check "pc4 abre la web de srv" "paso 1: ¿está httpd en marcha en srv?" \
  bash -c "podman exec rl-pc4 curl -s --max-time 3 http://10.10.2.10/ | grep -q 'Hola desde srv'"
summary
