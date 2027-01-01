#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "08 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 07
  check "web entra en srv por el SSH publicado (ejercicio 06)" "bash scripts/escenario.sh 07" \
    bash -c "podman exec rl-web ssh -o BatchMode=yes ana@198.51.100.2 true"
  check "srv sirve el panel con mTLS (ejercicio 07)" "bash scripts/escenario.sh 07" listening srv tcp 8443
  pre_no_equipo router2
  pre_no_equipo pc4
  pre_no_red rl-sede2
  pre_done
fi

# handshake_reciente EQUIPO IFACE ORIGEN DESTINO: un ping de ORIGEN a DESTINO cruza el túnel, que tiene que haber
# hecho un handshake hace menos de 3 min (sin tráfico, WireGuard no renueva y el último puede ser antiguo)
handshake_reciente() {
  local t; en "$3" ping -c1 -W2 "$4" >/dev/null || true
  t=$(en "$1" wg show "$2" latest-handshakes | awk '{print $2}')
  [[ -n $t && $t != 0 && $(( $(date +%s) - t )) -lt 180 ]]
}

title "08 · VPN con WireGuard"
check "router: interfaz vpn de WireGuard en el puerto 51820" "paso 3:  ip link add vpn type wireguard  y  wg set vpn listen-port 51820 …" \
  bash -c "podman exec rl-router wg show vpn listen-port | grep -qx 51820"
check "web: el túnel con el router está vivo (handshake en los últimos 3 min)" "paso 3: ¿tiene cada lado la clave pública del otro?  wg show vpn" \
  handshake_reciente web vpn web 10.10.9.1
check "web va a la oficina por el túnel (ruta 10.10.0.0/16 por vpn)" "paso 3:  ip route add 10.10.0.0/16 dev vpn  en web" \
  bash -c "podman exec rl-web ip route get 10.10.2.10 | grep -qw 'dev vpn'"
check "ana entra en srv por SSH a través de la VPN" "paso 4: la zona vpn . dmz en el router, y la huella de srv en known_hosts de web" \
  bash -c "podman exec rl-web ssh -o BatchMode=yes -o ConnectTimeout=3 ana@10.10.2.10 true"
check "la LAN no abre conexiones hacia el portátil de ana" "paso 4: no añadas lan . vpn a las zonas" \
  cant_ping pc1 10.10.9.2
check "la IP pública ya no publica SSH" "paso 5:  nft -f /etc/nat.nft  con el nat.nft del 04" \
  bash -c "! podman exec rl-atacante nc -z -w2 198.51.100.2 22"
check "la web sigue publicada en la IP pública" "paso 5: deja el 80 y el 443 en la regla de DNAT" \
  bash -c "podman exec rl-atacante curl -sk --max-time 3 https://198.51.100.2/ | grep -q 'Hola desde srv'"
check "router2: lan 10.20.1.254/24 y wan 198.51.100.3/24" "paso 7: ip addr add … en router2" \
  bash -c "podman exec rl-router2 ip -o -4 addr | grep -q 'lan .*10.20.1.254/24' && podman exec rl-router2 ip -o -4 addr | grep -q 'wan .*198.51.100.3/24'"
check "el túnel entre sedes está vivo" "paso 7: interfaces sede2 (router) y oficina (router2), cada una con la clave del otro" \
  handshake_reciente router sede2 pc1 10.20.1.10
check "router manda la sede 2 por el túnel" "paso 7:  ip route add 10.20.0.0/16 dev sede2" \
  bash -c "podman exec rl-router ip route get 10.20.1.10 | grep -qw 'dev sede2'"
check "pc1 → pc4 (de sede a sede)" "paso 7: zonas lan . sede2 y sede2 . lan; ruta de vuelta en router2" can_ping pc1 10.20.1.10
check "pc4 abre la web de srv" "paso 7: zona sede2 . dmz" \
  bash -c "podman exec rl-pc4 curl -s --max-time 3 http://10.10.2.10/ | grep -q 'Hola desde srv'"
summary
