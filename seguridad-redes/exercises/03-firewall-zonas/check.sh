#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
F="$(dirname "$0")/router.nft"
if pre_mode; then
  title "03 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 02
  check "srv tiene su firewall de host (ejercicio 02)" "bash scripts/escenario.sh 02" \
    bash -c "podman exec rl-srv nft list chain inet filtro entrada | grep -q 'policy drop'"
  pre_done
fi

# Prueba desde internet con una ruta hacia la oficina, y la quita al terminar (como en el 01, paso 3)
desde_internet() {
  podman exec rl-atacante ip route replace 10.10.0.0/16 via 198.51.100.2
  podman exec rl-atacante "$@"; local rc=$?
  podman exec rl-atacante ip route del 10.10.0.0/16 via 198.51.100.2
  return $rc
}
# en_cadena PATRÓN: la cadena reenvio del router contiene PATRÓN; primera_regla: y es su primera regla
en_cadena() { podman exec rl-router nft list chain inet filtro reenvio | grep -q -- "$1"; }
primera_regla() { podman exec rl-router nft list chain inet filtro reenvio | grep -A1 'hook forward' | grep -q -- "$1"; }

title "03 · Firewall perimetral por zonas"
check "el router tiene la cadena reenvio (tabla inet filtro, hook forward)" "paso 2:  nft add chain inet filtro reenvio '{ type filter hook forward … }'" \
  en_cadena 'hook forward'
check "su política es drop" "paso 4:  nft chain inet filtro reenvio '{ policy drop; }'" en_cadena 'policy drop'
check "la primera regla acepta las conexiones establecidas" "paso 2: ct state established,related accept, la primera" \
  primera_regla 'ct state established,related accept'
check "la cadena decide con el mapa de zonas" "paso 3:  nft add rule inet filtro reenvio iifname . oifname vmap @zonas" \
  en_cadena 'iifname . oifname vmap @zonas'
check "lo que se descarta se apunta en el grupo de log 1" "paso 4:  log prefix '\"fw-descarta \"' group 1" \
  en_cadena 'log prefix .* group 1'
check "la LAN ve la web de srv (lan → dmz)" "¿lan . dmz salta a una cadena que acepta el 80?" bash -c "podman exec rl-pc1 curl -s --max-time 3 http://10.10.2.10/ | grep -q 'Hola desde srv'"
check "la LAN llega al HTTPS de srv" "¿y el 443?" bash -c "podman exec rl-pc3 nc -z -w2 10.10.2.10 443"
check "la LAN sale a internet (lan → wan)" "¿está lan . wan : accept en el mapa?" bash -c "podman exec rl-pc1 curl -s --max-time 3 http://198.51.100.80/ | grep -q Bienvenido"
check "el DNS de la oficina resuelve" "lo atiende el propio router: no pasa por reenvio" bash -c "podman exec rl-pc1 dig +short +time=2 +tries=1 www.oficina.lab | grep -q 10.10.2.10"
check "la web sigue publicada en internet (wan → dmz por DNAT)" "paso 3: wan_dmz con ct status dnat accept" bash -c "podman exec rl-web curl -s --max-time 3 http://198.51.100.2/ | grep -q 'Hola desde srv'"
check "srv sale a internet (dmz → wan)" "paso 3: dmz_wan acepta el 80 y el 443" bash -c "podman exec rl-srv curl -s --max-time 3 http://198.51.100.80/ | grep -q Bienvenido"
check "srv ya no llega a la LAN (dmz → lan)" "dmz . lan no debe estar en el mapa" cant_ping srv 10.10.1.10
check "desde internet ya no se llega a la LAN" "wan . lan no debe estar en el mapa" desde_internet sh -c '! ping -c1 -W2 10.10.1.10'
check "desde internet solo se llega a srv por la IP pública" "wan_dmz solo acepta lo que pasó por el DNAT" desde_internet sh -c '! curl -s --max-time 3 http://10.10.2.10/'
check "el router apuntó a srv intentando llegar a la LAN (/tmp/descartes.pcap)" "paso 6: la captura de nflog:1 mientras srv escanea a pc2" \
  bash -c "podman exec rl-router tshark -r /tmp/descartes.pcap -T fields -e nflog.prefix -e ip.src 2>/dev/null | grep -q 'fw-descarta.*10.10.2.10'"
check "guardaste las reglas en exercises/03-firewall-zonas/router.nft" "paso 7:  podman cp rl-router:/etc/router.nft exercises/03-firewall-zonas/router.nft" \
  bash -c "grep -q 'hook forward' '$F' && grep -q 'dnat to' '$F'"
summary
