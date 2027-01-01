#!/usr/bin/env bash
# Enchufa a la LAN dos equipos mal configurados. No es un ataque: son dos errores de los que pasan en cualquier oficina.
#   impresora → alguien le puso a mano la IP de la puerta de enlace (10.10.1.254) y de vez en cuando habla con pc1
#   wifi      → un router wifi de casa enchufado por la boca de la LAN: reparte sus direcciones (192.168.1.0/24) por DHCP
# Uso: bash exercises/13-fallos-lan/averias.sh   (no lo leas hasta el paso 7: el ejercicio es averiguarlo)
set -euo pipefail
cd "$(dirname "$0")/../.."
en() { local e=$1; shift; podman exec "rl-$e" "$@"; }
podman rm -f rl-impresora rl-wifi >/dev/null 2>&1 || true

bash scripts/equipo.sh impresora rl-lan >/dev/null
en impresora ip addr add 10.10.1.254/24 dev eth0
podman exec -d rl-impresora ping -q -i 20 10.10.1.10 >/dev/null    # la impresora avisa a pc1 de vez en cuando

bash scripts/equipo.sh wifi rl-lan >/dev/null
en wifi ip addr add 192.168.1.1/24 dev eth0
en wifi dnsmasq --port=0 --interface=eth0 --bind-interfaces --dhcp-authoritative \
  --dhcp-range=192.168.1.100,192.168.1.199,12h --dhcp-option=option:router,192.168.1.1 \
  --dhcp-option=option:dns-server,192.168.1.1 --log-dhcp --log-facility=/var/log/dnsmasq.log
echo "✔ dos equipos nuevos en la LAN. Algo ha dejado de funcionar: mira qué le pasa a pc1"
