#!/usr/bin/env bash
# Rompe la red de dos sedes (ejercicio 13) de una de cinco formas, para practicar el diagnóstico capa por capa.
# Uso: bash exercises/14-diagnostico/averia.sh N     (N = 1…5)
# Solo describe el síntoma, como lo contaría un usuario. No leas más abajo hasta resolverla.
set -euo pipefail
cd "$(dirname "$0")/../.."
en() { local e=$1; shift; podman exec "rl-$e" "$@"; }
# check.sh mira aquí qué averías has practicado
hechas=exercises/14-diagnostico/.averias

case ${1:-} in
  1) en pc4 ip link set eth0 down
     echo "🔧 Avería 1 lista. Síntoma: «desde pc4 no llego a nada, ni a mi propio router»." ;;
  2) en pc4 ip route del default
     echo "🔧 Avería 2 lista. Síntoma: «pc4 ve a su router, pero no llega a la web de srv»." ;;
  3) en router2 sysctl -qw net.ipv4.ip_forward=0
     echo "🔧 Avería 3 lista. Síntoma: «pc4 tiene IP y ruta, pero de su router no pasa»." ;;
  4) en srv nft add table ip filtro
     en srv nft add chain ip filtro entrada '{ type filter hook input priority 0; }'
     en srv nft add rule ip filtro entrada ip saddr 10.20.0.0/16 tcp dport 80 drop
     echo "🔧 Avería 4 lista. Síntoma: «desde pc4 el ping a srv funciona, pero la web no carga»." ;;
  5) en router2 vtysh -c 'conf t' -c 'router ospf' -c 'no network 10.20.0.0/16 area 0' >/dev/null
     echo "🔧 Avería 5 lista. Síntoma: «desde la oficina, la sede 2 entera ha desaparecido»." ;;
  *) sed -n '2,4p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
echo "$1" >> "$hechas"
