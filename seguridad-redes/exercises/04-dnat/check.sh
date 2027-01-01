#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
F="$(dirname "$0")/router.nft"
if pre_mode; then
  title "04 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 03
  check "el router tiene el firewall por zonas (ejercicio 03)" "bash scripts/escenario.sh 03" \
    bash -c "podman exec rl-router nft list chain inet filtro reenvio | grep -q 'policy drop'"
  pre_done
fi

# Prueba desde internet con una ruta hacia la oficina, y la quita al terminar (como en el 01, paso 3)
desde_internet() {
  podman exec rl-atacante ip route replace 10.10.0.0/16 via 198.51.100.2
  podman exec rl-atacante "$@"; local rc=$?
  podman exec rl-atacante ip route del 10.10.0.0/16 via 198.51.100.2
  return $rc
}
# Las reglas dnat del router: todas deben mirar el destino (la IP pública, o la .3 del reto 4)
dnat() { podman exec rl-router nft list chain ip nat prerouting | grep 'dnat to'; }
todas_con_destino() { dnat >/dev/null && ! dnat | grep -vq 'ip daddr '; }

title "04 · Publicar servicios con DNAT"
check "cada regla DNAT mira el destino (ip daddr 198.51.100.2)" "paso 2:  nft replace rule ip nat prerouting handle N … ip daddr 198.51.100.2 …" todas_con_destino
check "desde internet ya no se llega a la LAN por el puerto 80" "¿queda alguna regla dnat sin ip daddr?" desde_internet sh -c '! curl -s --max-time 3 http://10.10.1.77/'
check "la web sigue publicada en internet" "paso 2: la regla del 80 con la IP pública" bash -c "podman exec rl-web curl -s --max-time 3 http://198.51.100.2/ | grep -q 'Hola desde srv'"
check "el HTTPS está publicado en internet" "paso 3: otra regla dnat para el 443" bash -c "podman exec rl-web curl -sk --max-time 3 https://198.51.100.2/ | grep -q 'Hola desde srv'"
check "desde la LAN, la IP pública también lleva a srv (hairpin)" "paso 5: la regla sin iifname wan" bash -c "podman exec rl-pc1 curl -s --max-time 3 http://198.51.100.2/ | grep -q 'Hola desde srv'"
check "la oficina sigue saliendo a internet (masquerade)" "no borres la cadena postrouting" bash -c "podman exec rl-pc1 curl -s --max-time 3 http://198.51.100.80/ | grep -q Bienvenido"
check "el firewall del 03 sigue en pie" "bash scripts/escenario.sh 03 y repite el ejercicio" cant_ping srv 10.10.1.10
check "guardaste las reglas en exercises/04-dnat/router.nft" "paso 6:  podman cp rl-router:/etc/router.nft exercises/04-dnat/router.nft" \
  bash -c "grep -q 'ip daddr 198.51.100.2' '$F' && grep -q 'hook forward' '$F'"
summary
