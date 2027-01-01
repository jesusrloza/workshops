#!/usr/bin/env bash
# Aplica y arregla las averías 2 a 5, una tras otra (lo usa test-workshop.py antes de «Verifica»).
# Los diagnósticos, paso a paso, están en solution/README.md.
set -euo pipefail
cd "$(dirname "$0")/../../.."
en() { local e=$1; shift; podman exec "rl-$e" "$@"; }
a() { bash exercises/14-diagnostico/averia.sh "$1" >/dev/null; }
a 2; en pc4 ip route add default via 10.20.1.254
a 3; en router2 sysctl -qw net.ipv4.ip_forward=1
a 4; en srv nft delete table ip filtro
a 5; en router2 vtysh -c 'conf t' -c 'router ospf' -c 'network 10.20.0.0/16 area 0' >/dev/null
# OSPF vuelve a anunciar la sede 2; tras varios cambios seguidos, FRR espacia sus cálculos hasta 5 s
for _ in $(seq 30); do en router ip route show 10.20.1.0/24 | grep -q ospf && break; sleep 0.5; done
echo "✔ averías 2–5 aplicadas y arregladas"
