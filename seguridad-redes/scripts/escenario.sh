#!/usr/bin/env bash
# Reconstruye la red tal como queda al terminar un ejercicio, para retomar el taller.
# Uso: bash scripts/escenario.sh oficina → la oficina de Redes Linux (final del 10) más el atacante: la base del 01
#      bash scripts/escenario.sh 01      → estado final del ejercicio 01 (es la oficina: el 01 solo observa)
#      bash scripts/escenario.sh 02      → estado final del ejercicio 02 (firewall de host en srv)
#      bash scripts/escenario.sh 03      → estado final del ejercicio 03 (firewall por zonas en el router)
#      bash scripts/escenario.sh 04      → estado final del ejercicio 04 (DNAT solo a la IP pública)
#      bash scripts/escenario.sh 05      → estado final del ejercicio 05 (log limitado, ritmo por IP y lista de bloqueo)
#      bash scripts/escenario.sh 06      → estado final del ejercicio 06 (SSH con claves en srv y pc1; srv de bastión)
#      bash scripts/escenario.sh 07      → estado final del ejercicio 07 (CA de la oficina en pc2, HTTPS firmado y panel con mTLS)
#      bash scripts/escenario.sh 08      → estado final del ejercicio 08 (VPN de ana desde web y túnel con la sede 2)
#      bash scripts/escenario.sh 09      → estado final del ejercicio 09 (la sede 2 por IPsec en lugar de WireGuard)
#      bash scripts/escenario.sh 10      → estado final del ejercicio 10 (la LAN navega por Squid; nginx delante de la web de srv)
#      bash scripts/escenario.sh 11      → estado final del ejercicio 11 (Suricata en el router, en modo IDS, con las reglas de la oficina)
#      bash scripts/escenario.sh 12      → estado final del ejercicio 12 (la captura del incidente en /tmp/oficina.pcapng del router; tarda un minuto)
#      bash scripts/escenario.sh 13      → estado final del ejercicio 13 (el switch de la LAN con inspección ARP y DHCP snooping)
#      bash scripts/escenario.sh 14      → estado final del ejercicio 14 (firewall de host en pc1, SSH a la DMZ solo para @admins y el panel en /admin/ con certificado)
#      bash scripts/escenario.sh down    → lo borra todo (como cleanup.sh -y)
# Borra antes los equipos y redes del laboratorio (rl-*).
set -euo pipefail
cd "$(dirname "$0")/.."
q() { "$@" >/dev/null; }
en() { local e=$1; shift; podman exec "rl-$e" "$@"; }

upoficina() {
  RL_IMAGE=localhost/rl-sec:1 q bash ../redes-linux/scripts/escenario.sh 10
  q bash scripts/equipo.sh atacante rl-isp
  en atacante ip addr add 198.51.100.66/24 dev eth0
}
up01() { upoficina; }
up02() {
  up01
  podman cp exercises/02-firewall-host/solution/srv.nft rl-srv:/etc/srv.nft
  en srv nft -f /etc/srv.nft
}
up03() {
  up02
  podman cp exercises/03-firewall-zonas/solution/router.nft rl-router:/etc/router.nft
  en router nft -f /etc/router.nft
}
up04() {
  up03
  podman cp exercises/04-dnat/solution/nat.nft rl-router:/etc/nat.nft
  en router nft -f /etc/nat.nft
}
up05() {
  up04
  podman cp exercises/05-conntrack/solution/router.nft rl-router:/etc/router.nft
  en router nft -f /etc/router.nft
}
# sshd con el usuario ana (sin contraseña: solo claves) en el equipo $1
sshd_ana() {
  en "$1" sh -c "ssh-keygen -A >/dev/null && adduser -D -s /bin/sh ana && echo 'ana:*' | chpasswd -e >/dev/null && install -d -o ana -g ana -m 700 /home/ana/.ssh && /usr/sbin/sshd"
}
# añade la clave pública de root en $1 a las autorizadas de ana en $2
autoriza() {
  en "$1" cat /root/.ssh/id_ed25519.pub | podman exec -i "rl-$2" sh -c 'cat >> /home/ana/.ssh/authorized_keys && chown ana:ana /home/ana/.ssh/authorized_keys && chmod 600 /home/ana/.ssh/authorized_keys'
}
up06() {
  up05
  local d=exercises/06-ssh/solution
  podman cp $d/srv.nft rl-srv:/etc/srv.nft;       en srv nft -f /etc/srv.nft
  podman cp $d/router.nft rl-router:/etc/router.nft; en router nft -f /etc/router.nft
  podman cp $d/nat.nft rl-router:/etc/nat.nft;    en router nft -f /etc/nat.nft
  podman cp $d/10-oficina.conf rl-srv:/etc/ssh/sshd_config.d/10-oficina.conf
  sshd_ana srv; sshd_ana pc1
  en srv sh -c 'mkdir -p /panel && echo "Panel de administración de srv" > /panel/index.html && httpd -p 127.0.0.1:8080 -h /panel'
  for e in pc1 web; do en $e ssh-keygen -q -t ed25519 -N '' -C "ana@$e" -f /root/.ssh/id_ed25519; done
  autoriza pc1 srv; autoriza web srv; autoriza web pc1
  en pc1 sh -c 'ssh-keyscan -t ed25519 srv.oficina.lab >> /root/.ssh/known_hosts 2>/dev/null'
  en web sh -c 'ssh-keyscan -t ed25519 198.51.100.2 >> /root/.ssh/known_hosts 2>/dev/null'
  en srv ssh-keyscan -t ed25519 10.10.1.10 2>/dev/null | podman exec -i rl-web sh -c 'cat >> /root/.ssh/known_hosts'
}

# firma en la CA (pc2) la petición $2 que está en el equipo $1, con las extensiones $3; deja el certificado en $1:$4
firma() {
  en "$1" cat "$2" | podman exec -i rl-pc2 sh -c 'cat > /tmp/peticion.csr'
  podman cp "exercises/07-tls-pki/solution/$3" rl-pc2:/tmp/ext
  en pc2 openssl x509 -req -in /tmp/peticion.csr -CA /root/ca/ca.crt -CAkey /root/ca/ca.key -days "$5" -extfile /tmp/ext 2>/dev/null \
    | podman exec -i "rl-$1" sh -c "cat > $4"
}
up07() {
  up06
  local d=exercises/07-tls-pki/solution
  podman cp $d/srv.nft rl-srv:/etc/srv.nft;       en srv nft -f /etc/srv.nft
  podman cp $d/router.nft rl-router:/etc/router.nft; en router nft -f /etc/router.nft
  en pc2 sh -c 'mkdir -p /root/ca && cd /root/ca && openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout ca.key -out ca.crt -days 3650 -subj "/O=Oficina Lab/CN=CA de la oficina" -addext "keyUsage = critical, keyCertSign, cRLSign" 2>/dev/null && chmod 600 ca.key'
  en srv openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout /etc/tls/www.key -out /etc/tls/www.csr -subj "/O=Oficina Lab/CN=www.oficina.lab" 2>/dev/null
  firma srv /etc/tls/www.csr servidor.ext /etc/tls/www.crt 90
  en pc2 cat /root/ca/ca.crt | podman exec -i rl-srv sh -c 'cat > /etc/tls/ca.crt'
  en srv pkill socat || true
  podman exec -d rl-srv socat openssl-listen:443,reuseaddr,fork,cert=/etc/tls/www.crt,key=/etc/tls/www.key,verify=0 tcp:127.0.0.1:80 >/dev/null
  podman exec -d rl-srv socat openssl-listen:8443,reuseaddr,fork,cert=/etc/tls/www.crt,key=/etc/tls/www.key,cafile=/etc/tls/ca.crt,verify=1 tcp:127.0.0.1:8080 >/dev/null
  en pc2 cat /root/ca/ca.crt | podman exec -i rl-pc1 sh -c 'cat > /root/ca.crt && cat /root/ca.crt >> /etc/ssl/certs/ca-certificates.crt'
  en pc1 openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout /root/ana.key -out /root/ana.csr -subj "/O=Oficina Lab/CN=ana" 2>/dev/null
  firma pc1 /root/ana.csr cliente.ext /root/ana.crt 30
}
# crea en $1 la clave de WireGuard $2 (/etc/wireguard/$2.key y .pub)
claves() { en "$1" sh -c "mkdir -p /etc/wireguard && umask 077 && wg genkey > /etc/wireguard/$2.key && wg pubkey < /etc/wireguard/$2.key > /etc/wireguard/$2.pub"; }
# interfaz WireGuard $2 en $1 con la clave $3, escuchando en el puerto $4 (vacío: uno al azar)
wg_if() { en "$1" sh -c "ip link add $2 type wireguard && wg set $2 private-key /etc/wireguard/$3.key ${4:+listen-port $4} && ip link set $2 up"; }
# en $1, la interfaz $2 acepta a la clave $4 (de $3) con allowed-ips $5 y, si se da, endpoint $6
par() { en "$1" wg set "$2" peer "$(en "$3" cat "/etc/wireguard/$4.pub")" allowed-ips "$5" ${6:+endpoint "$6"}; }
up08() {
  up07
  local d=exercises/08-vpn-wireguard/solution
  podman cp $d/router.nft rl-router:/etc/router.nft; en router nft -f /etc/router.nft
  podman cp exercises/04-dnat/solution/nat.nft rl-router:/etc/nat.nft; en router nft -f /etc/nat.nft   # sin el SSH del 06
  # acceso remoto: ana (web) → router
  claves router router; claves web ana
  wg_if router vpn router 51820; en router ip addr add 10.10.9.1/24 dev vpn
  wg_if web vpn ana;             en web ip addr add 10.10.9.2/24 dev vpn
  par router vpn web ana 10.10.9.2/32
  par web vpn router router 10.10.0.0/16 198.51.100.2:51820
  en web ip route add 10.10.0.0/16 dev vpn
  en srv cat /etc/ssh/ssh_host_ed25519_key.pub | cut -d' ' -f1,2 | sed 's/^/10.10.2.10 /' | podman exec -i rl-web sh -c 'cat >> /root/.ssh/known_hosts'
  # la sede 2 y el túnel entre sedes
  q bash scripts/red.sh rl-sede2
  q bash scripts/equipo.sh router2 rl-sede2:lan rl-isp:wan
  q bash scripts/equipo.sh pc4 rl-sede2
  en router2 sh -c 'ip addr add 10.20.1.254/24 dev lan && ip addr add 198.51.100.3/24 dev wan && sysctl -qw net.ipv4.ip_forward=1'
  en pc4 sh -c 'ip addr add 10.20.1.10/24 dev eth0 && ip route add default via 10.20.1.254'
  claves router2 router2; claves router sede2
  wg_if router sede2 sede2 51821; wg_if router2 oficina router2 51820
  par router sede2 router2 router2 10.20.0.0/16 198.51.100.3:51820
  par router2 oficina router sede2 10.10.0.0/16 198.51.100.2:51821
  en router ip route add 10.20.0.0/16 dev sede2
  en router2 ip route add 10.10.0.0/16 dev oficina
}
up09() {
  up08
  local d=exercises/09-ipsec psk; psk=$(openssl rand -hex 32)
  en router ip link del sede2; en router2 ip link del oficina          # fuera el túnel de WireGuard entre sedes
  en router sh -c 'ip link add sede2 type xfrm if_id 42 && ip link set sede2 up && ip route add 10.20.0.0/16 dev sede2'
  en router2 sh -c 'ip link add oficina type xfrm if_id 42 && ip link set oficina up && ip route add 10.10.0.0/16 dev oficina'
  podman cp $d/router.conf rl-router:/etc/swanctl/conf.d/sede2.conf
  podman cp $d/router2.conf rl-router2:/etc/swanctl/conf.d/oficina.conf
  for r in router router2; do
    en $r sh -c "umask 077; printf '%s\n' 'secrets {' '	ike-sedes {' '		id-oficina = 198.51.100.2' '		id-sede2 = 198.51.100.3' '		secret = 0x$psk' '	}' '}' > /etc/swanctl/conf.d/psk.conf"
    podman exec -d rl-$r /usr/lib/strongswan/charon >/dev/null
    until en $r swanctl --stats >/dev/null 2>&1; do sleep 0.2; done   # espera a que charon abra su socket
    q en $r swanctl --load-all
  done
  q en router swanctl --initiate --child sede2
}
up10() {
  up09
  local d=exercises/10-proxy
  # internet: www.ejemplo.org con HTTPS y una descarga; pc1 se fía de su certificado
  en web sh -c 'mkdir -p /www/descargas /etc/tls && echo "MZ (no es un programa de verdad)" > /www/descargas/programa.exe && openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 90 -subj /CN=www.ejemplo.org -addext subjectAltName=DNS:www.ejemplo.org,DNS:ejemplo.org -keyout /etc/tls/ejemplo.key -out /etc/tls/ejemplo.crt 2>/dev/null'
  podman exec -d rl-web socat openssl-listen:443,reuseaddr,fork,cert=/etc/tls/ejemplo.crt,key=/etc/tls/ejemplo.key,verify=0 tcp:127.0.0.1:80 >/dev/null
  en web cat /etc/tls/ejemplo.crt | podman exec -i rl-pc1 sh -c 'cat >> /etc/ssl/certs/ca-certificates.crt'
  # proxy en el router, y la web de la LAN solo por él
  podman cp $d/squid.conf rl-router:/etc/squid/oficina.conf
  en router sh -c 'echo .apuestas.example > /etc/squid/dominios-bloqueados.txt && squid -f /etc/squid/oficina.conf'
  podman cp $d/solution/router.nft rl-router:/etc/router.nft; en router nft -f /etc/router.nft
  # proxy inverso delante de la aplicación de srv
  podman cp $d/oficina-nginx.conf rl-srv:/etc/nginx/http.d/oficina.conf
  en srv rm /etc/nginx/http.d/default.conf
  en srv pkill -f '^socat openssl-listen:443,'; en srv pkill -f '^httpd -p 80 '
  en srv httpd -p 127.0.0.1:8081 -h /www; en srv nginx
  en pc2 cat /root/ca/ca.crt | podman exec -i rl-web sh -c 'cat > /root/oficina-ca.crt'
}

up11() {
  up10
  local d=exercises/11-ids
  podman cp $d/oficina.yaml rl-router:/etc/suricata/oficina.yaml
  podman cp $d/oficina.rules rl-router:/etc/suricata/oficina.rules
  en router sh -c 'printf "%s\n" "# El ping ya lo avisa la regla 1000001 de la oficina" "suppress gen_id 1, sig_id 2100366" >> /etc/suricata/threshold.config'
  q en router suricata -c /etc/suricata/oficina.yaml --af-packet -D
  until en router grep -q 'Engine started' /var/log/suricata/suricata.log 2>/dev/null; do sleep 1; done
}

up12() {
  up11
  bash exercises/12-analisis-trafico/trafico.sh >/dev/null
  q en router tshark -i wan -i lan -a duration:60 -q -w /tmp/oficina.pcapng 2>/dev/null
}

up13() {
  up12
  # El switch es el bridge de rl-lan, en el espacio de red de Podman (rootless)
  podman unshare --rootless-netns nft -D LAN="$(podman network inspect rl-lan --format '{{.NetworkInterface}}')" \
    -D ROUTER="$(en router cat /sys/class/net/lan/address)" -f exercises/13-fallos-lan/switch.nft
}

up14() {
  up12
  local d=exercises/14-zero-trust
  podman cp $d/pc1.nft rl-pc1:/etc/pc1.nft;                en pc1 nft -f /etc/pc1.nft
  podman cp $d/solution/router.nft rl-router:/etc/router.nft; en router nft -f /etc/router.nft
  podman cp $d/solution/srv.nft rl-srv:/etc/srv.nft;       en srv nft -f /etc/srv.nft
  podman cp $d/oficina-nginx.conf rl-srv:/etc/nginx/http.d/oficina.conf
  en srv nginx -s reload; en srv pkill -f '^socat openssl-listen:8443,'
}

case ${1:-} in
  oficina|01|02|03|04|05|06|07|08|09|10|11|12|13|14) bash scripts/cleanup.sh -y >/dev/null; "up$1"; echo "✔ escenario $1 listo"; bash scripts/topologia.sh ;;
  down)  bash scripts/cleanup.sh -y ;;
  *)     sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
