#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "15 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 14
  for e in router2 pc4; do pre_equipo $e "bash scripts/escenario.sh 14"; done
  check "pc4 llega a srv por el túnel IPsec (ejercicio 09)" "bash scripts/escenario.sh 14" can_ping pc4 10.10.2.10
  check "el router tiene el set admins (ejercicio 14)" "bash scripts/escenario.sh 14" \
    podman exec rl-router nft list set inet filtro admins
  check "nginx pide certificado para /admin/ (ejercicio 14)" "bash scripts/escenario.sh 14" \
    bash -c "[ \"\$(podman exec rl-pc1 curl -s --max-time 3 -o /dev/null -w '%{http_code}' https://www.oficina.lab/admin/)\" = 403 ]"
  check "Suricata está en marcha en el router (ejercicio 11)" "bash scripts/escenario.sh 14" \
    podman exec rl-router suricatasc -c uptime
  pre_done
fi

# ¿Cuántas alertas 1000010 hay desde la IP $1?
alertas() { podman exec rl-router grep -c "\[1:1000010:.* $1:[0-9]* -> 10.10.2.10:22" /var/log/suricata/fast.log; }
# Prueba que pc3 dispara la alerta 1000010 y pc1 no
ids_pc3() {
  local ip a; ip=$(podman exec rl-pc3 ip -o -4 addr show dev eth0 | awk '{print $4}' | cut -d/ -f1)
  a=$(alertas "$ip"); podman exec rl-pc3 nc -w 1 10.10.2.10 22; sleep 2
  [ "$(alertas "$ip")" -gt "$a" ]
}
ids_pc1() {
  local a; a=$(alertas 10.10.1.10)
  podman exec rl-pc1 ssh -o BatchMode=yes -o ConnectTimeout=5 ana@srv.oficina.lab true; sleep 2
  [ "$(alertas 10.10.1.10)" -eq "$a" ]
}
# Captura en la wan de router2 mientras luis entra en srv: tiene que haber ESP y ningún SSH en claro
tunel_cifra() {
  podman exec -d rl-pc4 sh -c 'sleep 1; ssh -o BatchMode=yes luis@srv.oficina.lab true' >/dev/null
  podman exec rl-router2 tshark -i wan -a duration:4 -q -w /tmp/check15.pcapng 2>/dev/null
  [ "$(podman exec rl-router2 tshark -r /tmp/check15.pcapng -Y esp 2>/dev/null | wc -l)" -gt 0 ] &&
    [ "$(podman exec rl-router2 tshark -r /tmp/check15.pcapng -Y 'tcp.port == 22' 2>/dev/null | wc -l)" -eq 0 ]
}
admin() { podman exec rl-pc4 curl -s --max-time 3 "$@" https://www.oficina.lab/admin/; }

title "15 · Reto: un administrador en la sede 2"
echo "Firewall de router2"
check "router2: entrada y reenvío con política drop" "dos cadenas con  policy drop  en una tabla inet" \
  bash -c "podman exec rl-router2 nft list ruleset | grep -c 'hook \(input\|forward\) .*policy drop' | grep -qx 2"
check "desde internet, el IKE de router2 ya no contesta a cualquiera" "en entrada, IKE y ESP solo con  ip saddr 198.51.100.2" \
  bash -c "! podman exec rl-atacante nmap -n -sU -p 500 198.51.100.3 | grep -q '^500/udp *open '"
check "el túnel sigue en pie: pc4 llega a srv" "¿dejaste pasar IKE y ESP de router?  swanctl --list-sas  en router2" \
  can_ping pc4 10.10.2.10
check "de la oficina a la sede 2, solo ping (pc3 no llega al 22 de pc4)" "en reenvío, oficina → lan solo  icmp type echo-request" \
  bash -c "podman exec rl-pc1 ping -c1 -W2 10.20.1.10 && podman exec rl-pc3 nmap -n -Pn -p 22 10.20.1.10 | grep -q '^22/tcp *filtered'"
check "pc4 no sale directo a internet" "en reenvío de router2, nada de lan → wan" \
  bash -c "! podman exec rl-pc4 curl -s --max-time 3 http://198.51.100.80/"
echo "La sede 2 navega por la central"
check "pc4 usa el DNS de la oficina" "nameserver 10.10.1.254  en /etc/resolv.conf de pc4" \
  bash -c "podman exec rl-pc4 getent hosts www.oficina.lab | grep -qw 10.10.2.10"
check "pc4 navega por el proxy del router" "acl oficina de Squid: añade 10.20.0.0/16 y  squid -k reconfigure" \
  bash -c "podman exec rl-pc4 curl -s --max-time 5 -x http://10.10.1.254:3128 http://ejemplo.org/ | grep -q 'Bienvenido a internet'"
check "el proxy bloquea a la sede 2 lo mismo que a la LAN" "no le des a la sede 2 un http_access antes de los deny" \
  bash -c "[ \"\$(podman exec rl-pc4 curl -s --max-time 5 -o /dev/null -w '%{http_code}' -x http://10.10.1.254:3128 http://apuestas.example/)\" = 403 ]"
echo "luis: SSH"
check "luis existe en srv y no tiene contraseña" "adduser -D … y  echo 'luis:*' | chpasswd -e  (como ana en el 06)" \
  podman exec rl-srv grep -q '^luis:\*:' /etc/shadow
check "luis entra en srv desde pc4 con su clave" "AllowUsers, authorized_keys y la huella de srv en known_hosts de pc4" \
  podman exec rl-pc4 ssh -o BatchMode=yes -o ConnectTimeout=5 luis@srv.oficina.lab true
check "@admins tiene a pc4, pero no a toda la sede 2" "nft add element inet filtro admins '{ 10.20.1.10 }'" \
  bash -c "podman exec rl-router nft get element inet filtro admins '{ 10.20.1.10 }' && ! podman exec rl-router nft get element inet filtro admins '{ 10.20.1.11 }'"
echo "luis: el panel"
check "el certificado de luis (CN=luis) lo firma la CA de la oficina" "/root/luis.crt en pc4, firmado en pc2 con cliente.ext" \
  bash -c "podman exec rl-pc4 openssl x509 -in /root/luis.crt -noout -subject | grep -q 'CN *= *luis' && podman exec rl-pc4 cat /root/luis.crt | podman exec -i rl-pc2 openssl verify -CAfile /root/ca/ca.crt"
check "pc4 se fía de la CA: abre https://www.oficina.lab/ sin -k" "la CA, al final de /etc/ssl/certs/ca-certificates.crt de pc4" \
  bash -c "podman exec rl-pc4 curl -s --max-time 3 https://www.oficina.lab/ | grep -q 'Hola desde srv'"
check "/admin/ con el certificado de luis: el panel" "el map de nginx: una línea para CN=luis" \
  bash -c "$(declare -f admin); admin --cert /root/luis.crt --key /root/luis.key | grep -q Panel"
check "/admin/ desde pc4 sin certificado: 403" "no abras /admin/ por IP" \
  bash -c "$(declare -f admin); admin -o /dev/null -w '%{http_code}' | grep -qx 403"
echo "Detección"
check "Suricata avisa cuando pc3 intenta el SSH de srv (sid 1000010)" "regla en oficina.rules y  suricatasc -c reload-rules" \
  bash -c "$(declare -f alertas ids_pc3); ids_pc3"
check "… y no cuando entra pc1, que administra" "excluye 10.10.1.10 del origen:  [10.10.1.0/24,!10.10.1.10]" \
  bash -c "$(declare -f alertas ids_pc1); ids_pc1"
echo "Evidencia: el túnel cifra"
check "en la wan de router2, el SSH de luis solo se ve como ESP" "¿va por el túnel? ¿hay NAT o una ruta que lo saque por wan?" \
  bash -c "$(declare -f tunel_cifra); tunel_cifra"
echo "Nada roto"
check "desde internet, la oficina solo enseña 80 y 443" "no publiques nada más en el DNAT" \
  bash -c "[ \"\$(podman exec rl-atacante nmap -n -Pn -F --open 198.51.100.2 | grep -o '^[0-9]*/tcp' | tr '\n' ' ')\" = '80/tcp 443/tcp ' ]"
check "ana sigue entrando en pc1 por el bastión desde casa" "no toques la VPN ni el firewall de pc1" \
  podman exec rl-web ssh -o BatchMode=yes -o ConnectTimeout=5 -J ana@10.10.2.10 ana@10.10.1.10 true
check "ana sigue en el panel; pc3 sigue sin SSH a srv" "el map de ana y el set admins como en el 14" \
  bash -c "podman exec rl-pc1 curl -s --max-time 3 --cert /root/ana.crt --key /root/ana.key https://www.oficina.lab/admin/ | grep -q Panel && podman exec rl-pc3 nmap -n -Pn -p 22 10.10.2.10 | grep -q '^22/tcp *filtered'"
summary "🎉 ¡La oficina, de punta a punta! Has terminado Seguridad de redes."
