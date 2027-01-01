#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "09 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 08
  for e in router2 pc4; do pre_equipo $e "bash scripts/escenario.sh 08"; done
  check "router2 está en la sede 2 (ejercicio 08)" "bash scripts/escenario.sh 08" has_addr router2 10.20.1.254/24 lan
  check "web entra en la oficina por la VPN (ejercicio 08)" "bash scripts/escenario.sh 08" can_ping web 10.10.2.10
  pre_done
fi

xfrm42() { en "$1" ip -d link show "$2" | grep -q 'xfrm if_id 0x2a'; }
sas() { podman exec rl-router swanctl --list-sas --ike sede2 2>/dev/null; }

title "09 · IPsec entre sedes"
check "entre las sedes ya no hay WireGuard" "paso 1:  ip link del sede2  (router) y  ip link del oficina  (router2)" \
  bash -c "! podman exec rl-router wg show sede2 >/dev/null 2>&1 && ! podman exec rl-router2 wg show oficina >/dev/null 2>&1"
check "router: sede2 es una interfaz xfrm con if_id 42" "paso 2:  ip link add sede2 type xfrm if_id 42" xfrm42 router sede2
check "router2: oficina es una interfaz xfrm con if_id 42" "paso 2:  ip link add oficina type xfrm if_id 42" xfrm42 router2 oficina
check "charon corre en los dos routers" "paso 4:  podman exec -d rl-router /usr/lib/strongswan/charon  (y en router2)" \
  bash -c "podman exec rl-router pgrep charon >/dev/null && podman exec rl-router2 pgrep charon >/dev/null"
check "la clave compartida solo la lee root" "paso 3: escribe psk.conf con umask 077" \
  bash -c "for r in router router2; do f=/etc/swanctl/conf.d/psk.conf; podman exec rl-\$r sh -c \"[ ! -e \$f ] || [ \\\$(stat -c %a \$f) = 600 ]\" || exit 1; done"
check "la SA de IKE con router2 está establecida (IKEv2)" "paso 4:  swanctl --initiate --child sede2  en el router" \
  bash -c "$(declare -f sas); sas | grep -q 'ESTABLISHED, IKEv2'"
check "la SA de ESP cifra 10.10.0.0/16 ↔ 10.20.0.0/16" "paso 3: local_ts y remote_ts, al revés en cada lado" \
  bash -c "$(declare -f sas); sas | grep -q 'INSTALLED, TUNNEL, ESP' && sas | grep -q 'remote 10.20.0.0/16'"
check "pc1 → pc4 (de sede a sede, por IPsec)" "paso 2: las rutas por sede2 y oficina" can_ping pc1 10.20.1.10
check "pc4 abre la web de srv" "el firewall del router no cambia: la interfaz sigue llamándose sede2" \
  bash -c "podman exec rl-pc4 curl -s --max-time 3 http://10.10.2.10/ | grep -q 'Hola desde srv'"
check "ana sigue entrando por WireGuard (08)" "no toques la interfaz vpn" can_ping web 10.10.2.10
summary
