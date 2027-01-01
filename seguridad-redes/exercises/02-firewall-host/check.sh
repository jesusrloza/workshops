#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
F="$(dirname "$0")/srv.nft"
if pre_mode; then
  title "02 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 01
  pre_done
fi

title "02 · Firewall de host"
cadena() { en srv nft list chain inet filtro entrada; }
check "srv tiene la cadena entrada (tabla inet filtro, hook input)" "pasos 2 y 3:  nft add table inet filtro, y la cadena con type filter hook input" \
  bash -c "podman exec rl-srv nft list chain inet filtro entrada | grep -q 'hook input'"
check "su política es drop" "paso 4:  nft chain inet filtro entrada '{ policy drop; }'" bash -c "podman exec rl-srv nft list chain inet filtro entrada | grep -q 'policy drop'"
check "la primera regla acepta las conexiones establecidas" "paso 3: ct state established,related accept, la primera" \
  bash -c "podman exec rl-srv nft list chain inet filtro entrada | grep -A1 'hook input' | grep -q 'ct state established,related accept'"
check "lo que se descarta se apunta en el grupo de log 1" "paso 4:  nft add rule inet filtro entrada log prefix '\"srv-descarta \"' group 1" \
  bash -c "podman exec rl-srv nft list chain inet filtro entrada | grep -q 'log prefix .* group 1'"
check "pc1 ve la web de srv" "¿aceptas tcp dport 80?" bash -c "podman exec rl-pc1 curl -s --max-time 3 http://10.10.2.10/ | grep -q 'Hola desde srv'"
check "pc3 llega al HTTPS de srv" "¿aceptas tcp dport 443?" bash -c "podman exec rl-pc3 nc -z -w2 10.10.2.10 443"
check "el DNS de la oficina resuelve (pc1 → router → srv)" "¿aceptas udp dport 53?" bash -c "podman exec rl-pc1 dig +short +time=2 +tries=1 www.oficina.lab | grep -q 10.10.2.10"
check "la web sigue publicada en internet (DNAT)" "el DNAT del router lleva a srv:80; ¿lo aceptas?" bash -c "podman exec rl-web curl -s --max-time 3 http://198.51.100.2/ | grep -q 'Hola desde srv'"
check "pc1 puede hacer ping a srv" "paso 3:  icmp type echo-request accept" can_ping pc1 10.10.2.10
check "srv sigue saliendo a internet (gracias al estado)" "paso 3: sin ct state established,related, las respuestas no entran" \
  bash -c "podman exec rl-srv curl -s --max-time 3 http://198.51.100.80/ | grep -q Bienvenido"
check "el eco del 5000/udp ya no contesta" "el paso 4 descarta todo lo que no aceptas; ¿tienes alguna regla para el 5000?" \
  bash -c "! podman exec rl-pc3 sh -c 'echo hola | nc -u -w1 10.10.2.10 5000' | grep -q hola"
check "el 22/tcp sale filtrado, no cerrado" "paso 5: con policy drop, nmap no recibe respuesta" \
  bash -c "podman exec rl-pc3 nmap -n -Pn -p 22 10.10.2.10 | grep -q '22/tcp *filtered'"
check "srv apuntó descartes en /tmp/descartes.pcap" "paso 6: la captura de nflog:1 mientras pc3 escanea" \
  bash -c "podman exec rl-srv tcpdump -nr /tmp/descartes.pcap 2>/dev/null | grep -q ."
check "guardaste las reglas en exercises/02-firewall-host/srv.nft" "paso 7:  podman cp rl-srv:/etc/nftables.nft exercises/02-firewall-host/srv.nft" \
  grep -q 'policy drop' "$F"
summary
