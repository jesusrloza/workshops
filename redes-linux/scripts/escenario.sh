#!/usr/bin/env bash
# Reconstruye la red tal como queda al terminar un ejercicio, para retomar el taller
# (por ejemplo, después de reiniciar: las IPs y rutas de los equipos no se guardan).
# Uso: bash scripts/escenario.sh 03     → estado final del ejercicio 03
#      bash scripts/escenario.sh 04     → estado final del ejercicio 04 (y así hasta el 11, y el 13)
#      bash scripts/escenario.sh sede1  → la sede 1 completa (09) con OSPF hacia los enlaces: la base del reto 15
#      bash scripts/escenario.sh down   → lo borra todo (como cleanup.sh -y)
# Borra antes los equipos y redes del taller.
set -euo pipefail
cd "$(dirname "$0")/.."
q() { "$@" >/dev/null; }
en() { local e=$1; shift; podman exec "rl-$e" "$@"; }

up03() {
  q bash scripts/red.sh rl-lan
  q bash scripts/equipo.sh pc1 rl-lan; q bash scripts/equipo.sh pc2 rl-lan
  en pc1 ip addr add 10.10.1.10/24 dev eth0
  en pc2 ip addr add 10.10.1.20/24 dev eth0
}
up04() {
  up03
  q bash scripts/red.sh rl-dmz
  q bash scripts/equipo.sh srv rl-dmz
  q bash scripts/equipo.sh router rl-lan:lan rl-dmz:dmz
  en router ip addr add 10.10.1.254/24 dev lan
  en router ip addr add 10.10.2.254/24 dev dmz
  en router sysctl -qw net.ipv4.ip_forward=1
  en srv ip addr add 10.10.2.10/24 dev eth0
  en pc1 ip route add default via 10.10.1.254
  en pc2 ip route add 10.10.2.0/24 via 10.10.1.254
  en srv ip route add default via 10.10.2.254
}
up05() {
  up04
  en pc1 ip link set eth0 mtu 1500; en pc2 ip link set eth0 mtu 1500
  en router ip link set lan mtu 1500; en router ip link set dmz mtu 1400
  en srv ip link set eth0 mtu 1400
}
up06() {
  up05
  en srv sh -c 'mkdir -p /www && echo "Hola desde srv" > /www/index.html'
  en srv httpd -p 80 -h /www
  podman exec -d rl-srv socat udp-listen:5000,fork exec:cat >/dev/null
}
up07() {
  up06
  q bash scripts/red.sh rl-isp
  podman rm -f rl-router >/dev/null
  # FRR y ENLACES (vacíos salvo en upsede1): el mismo router, con FRR y los enlaces a la sede 2
  q bash scripts/equipo.sh ${FRR:-} router rl-lan:lan rl-dmz:dmz rl-isp:wan ${ENLACES:-}
  en router ip addr add 10.10.1.254/24 dev lan
  en router ip addr add 10.10.2.254/24 dev dmz
  en router ip addr add 198.51.100.2/24 dev wan
  en router ip link set lan mtu 1500; en router ip link set dmz mtu 1400
  en router sysctl -qw net.ipv4.ip_forward=1
  q en router arping -U -c1 -I lan 10.10.1.254; q en router arping -U -c1 -I dmz 10.10.2.254
  q bash scripts/equipo.sh web rl-isp
  en web ip addr add 198.51.100.80/24 dev eth0
  en web sh -c 'mkdir -p /www && echo "Bienvenido a internet" > /www/index.html'
  en web httpd -p 80 -h /www
  en router nft add table ip nat
  en router nft add chain ip nat postrouting '{ type nat hook postrouting priority srcnat; }'
  en router nft add rule ip nat postrouting oifname wan masquerade
  en router nft add chain ip nat prerouting '{ type nat hook prerouting priority dstnat; }'
  en router nft add rule ip nat prerouting iifname wan tcp dport 80 dnat to 10.10.2.10
}
up08() {
  up07
  podman cp exercises/08-dhcp/dhcp.conf rl-router:/etc/dhcp.conf
  en router dnsmasq --conf-file=/etc/dhcp.conf
  q bash scripts/equipo.sh pc3 rl-lan
  en pc3 udhcpc -i eth0 -f -q -n >/dev/null 2>&1
  en pc3 ip link set eth0 mtu 1500
}
up09() {
  up08
  podman cp exercises/09-dns/oficina.conf rl-srv:/etc/oficina.conf
  en srv dnsmasq --conf-file=/etc/oficina.conf
  en web dnsmasq --interface=eth0 --bind-interfaces --no-resolv --no-hosts --local=/ejemplo.org/ \
    --host-record=ejemplo.org,198.51.100.80 --host-record=www.ejemplo.org,198.51.100.80 --local-ttl=3600
  podman cp exercises/09-dns/resolvedor.conf rl-router:/etc/resolvedor.conf
  en router dnsmasq --conf-file=/etc/resolvedor.conf
  en pc1 sh -c 'echo nameserver 10.10.1.254 > /etc/resolv.conf'
}
up10() {
  up09
  en srv mkdir /etc/tls
  en srv openssl req -x509 -newkey rsa:2048 -nodes -days 30 -quiet -subj /CN=www.oficina.lab \
    -addext subjectAltName=DNS:www.oficina.lab,DNS:srv.oficina.lab -keyout /etc/tls/www.key -out /etc/tls/www.crt 2>/dev/null
  podman exec -d rl-srv socat openssl-listen:443,reuseaddr,fork,cert=/etc/tls/www.crt,key=/etc/tls/www.key,verify=0 tcp:127.0.0.1:80 >/dev/null
  podman exec rl-srv cat /etc/tls/www.crt | podman exec -i rl-pc1 sh -c 'cat > /root/www.crt'
}

up11() {
  up05
  en router ip addr add 2001:db8:10:1::1/64 dev lan
  en router ip addr add 2001:db8:10:2::1/64 dev dmz
  en router sysctl -qw net.ipv6.conf.all.forwarding=1
  en pc1 sysctl -qw net.ipv6.conf.eth0.autoconf=1
  podman cp exercises/11-ipv6/ra.conf rl-router:/etc/ra.conf
  en router dnsmasq --conf-file=/etc/ra.conf
  en srv ip addr add 2001:db8:10:2::10/64 dev eth0
  en srv sh -c 'mkdir -p /www && echo "Hola desde srv" > /www/index.html && httpd -p 80 -h /www'
  sleep 3   # el primer RA y el DAD de las direcciones nuevas
}
up13() {
  up04
  local r
  for r in rl-enlace1 rl-enlace2 rl-sede2; do q bash scripts/red.sh $r; done
  podman rm -f rl-router >/dev/null
  q bash scripts/equipo.sh --frr router rl-lan:lan rl-dmz:dmz rl-enlace1:enlace1 rl-enlace2:enlace2
  q bash scripts/equipo.sh --frr router2 rl-sede2:sede2 rl-enlace1:enlace1 rl-enlace2:enlace2
  q bash scripts/equipo.sh pc4 rl-sede2
  en router ip addr add 10.10.1.254/24 dev lan; en router ip addr add 10.10.2.254/24 dev dmz
  en router ip addr add 10.99.1.1/30 dev enlace1; en router ip addr add 10.99.2.1/30 dev enlace2
  en router2 ip addr add 10.20.1.254/24 dev sede2
  en router2 ip addr add 10.99.1.2/30 dev enlace1; en router2 ip addr add 10.99.2.2/30 dev enlace2
  en pc4 ip addr add 10.20.1.10/24 dev eth0; en pc4 ip route add default via 10.20.1.254
  for r in router router2; do en $r sysctl -qw net.ipv4.ip_forward=1; frr_up $r; done
  q en router arping -U -c1 -I lan 10.10.1.254; q en router arping -U -c1 -I dmz 10.10.2.254
  sleep 8   # la adyacencia: unos saludos (hello 2) y el intercambio de rutas
}
frr_up() {  # arranca ospfd con la configuración del ejercicio 13
  podman cp "exercises/13-ospf/$1.conf" "rl-$1:/etc/frr/frr.conf"
  en $1 sed -i 's/^ospfd=no/ospfd=yes/' /etc/frr/daemons
  en $1 sh -c '/usr/lib/frr/frrinit.sh start > /var/log/frr.log 2>&1'
}
upsede1() {
  q bash scripts/red.sh rl-enlace1; q bash scripts/red.sh rl-enlace2
  FRR=--frr ENLACES="rl-enlace1:enlace1 rl-enlace2:enlace2" up09
  en router ip addr add 10.99.1.1/30 dev enlace1; en router ip addr add 10.99.2.1/30 dev enlace2
  frr_up router
}

case ${1:-} in
  03|04|05|06|07|08|09|10|11|13|sede1) bash scripts/cleanup.sh -y >/dev/null; "up$1"; echo "✔ escenario del ejercicio $1 listo"; bash scripts/topologia.sh ;;
  down)  bash scripts/cleanup.sh -y ;;
  *)     sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
