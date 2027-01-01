#!/usr/bin/env bash
# Solución del reto 15: monta la sede 2 sobre la base  bash scripts/escenario.sh sede1
# Uso (desde redes-linux/):  bash exercises/15-reto-sede2/solution/sede2.sh
set -euo pipefail
cd "$(dirname "$0")/../../.."
en() { local e=$1; shift; podman exec "rl-$e" "$@"; }

# 1. Cables: la red de la sede, router2 con sus cuatro interfaces y los dos equipos
bash scripts/red.sh rl-sede2
bash scripts/equipo.sh --frr router2 rl-sede2:sede2 rl-enlace1:enlace1 rl-enlace2:enlace2 rl-isp:wan
bash scripts/equipo.sh pc4 rl-sede2
bash scripts/equipo.sh pc5 rl-sede2

# 2. Direcciones y reenvío
en router2 ip addr add 10.20.1.254/24 dev sede2
en router2 ip addr add 10.99.1.2/30 dev enlace1
en router2 ip addr add 10.99.2.2/30 dev enlace2
en router2 ip addr add 198.51.100.3/24 dev wan
en router2 sysctl -w net.ipv4.ip_forward=1

# 3. OSPF: la configuración de router2 del ejercicio 13 sirve tal cual
podman cp exercises/13-ospf/router2.conf rl-router2:/etc/frr/frr.conf
en router2 sed -i 's/^ospfd=no/ospfd=yes/' /etc/frr/daemons
en router2 sh -c '/usr/lib/frr/frrinit.sh start > /var/log/frr.log 2>&1'

# 4. NAT solo hacia la línea propia: entre sedes, las IPs viajan tal cual
en router2 nft add table ip nat
en router2 nft add chain ip nat postrouting '{ type nat hook postrouting priority srcnat; }'
en router2 nft add rule ip nat postrouting oifname wan masquerade

# 5. DHCP y DNS
podman cp exercises/15-reto-sede2/solution/sede2.conf rl-router2:/etc/sede2.conf
en router2 dnsmasq --conf-file=/etc/sede2.conf

# 6. Los equipos: pc4 a mano, pc5 por DHCP
en pc4 ip addr add 10.20.1.10/24 dev eth0
en pc4 ip route add default via 10.20.1.254
en pc4 sh -c 'echo nameserver 10.20.1.254 > /etc/resolv.conf'
en pc5 udhcpc -i eth0 -f -q -n

# OSPF tarda unos segundos en subir la adyacencia (hello 2): espera a la ruta
for _ in $(seq 20); do en router ip route show 10.20.1.0/24 | grep -q ospf && break; sleep 1; done
echo "✔ sede 2 montada"
