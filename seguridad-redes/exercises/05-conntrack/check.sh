#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
F="$(dirname "$0")/router.nft"
if pre_mode; then
  title "05 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 04
  check "el router publica la web solo en su IP pública (ejercicio 04)" "bash scripts/escenario.sh 04" \
    bash -c "podman exec rl-router nft list chain ip nat prerouting | grep -q 'ip daddr 198.51.100.2'"
  pre_done
fi


title "05 · conntrack, límites de tasa y logs"
check "el log del firewall lleva un límite de ritmo" "paso 4:  nft replace rule inet filtro reenvio handle N counter limit rate 10/second counter log …" \
  bash -c "podman exec rl-router nft list chain inet filtro reenvio | grep 'log prefix' | grep -q 'limit rate'"
check "la regla del log cuenta los paquetes (counter)" "paso 3: la palabra counter delante del log" \
  bash -c "podman exec rl-router nft list chain inet filtro reenvio | grep 'log prefix' | grep -q counter"
check "wan_dmz limita las conexiones nuevas por IP (set ritmo)" "paso 5:  nft insert rule inet filtro wan_dmz ct state new add @ritmo { … } counter drop" \
  bash -c "podman exec rl-router nft list chain inet filtro wan_dmz | grep -q 'add @ritmo { ip saddr limit rate over'"
check "una ráfaga desde internet se frena" "paso 5: ¿la regla del ritmo está delante de ct status dnat accept?" \
  bash -c "r=\$(podman exec rl-atacante sh -c 'for i in \$(seq 12); do curl -s -o /dev/null -w \"%{http_code} \" --max-time 1 http://198.51.100.2/; done'); echo \"\$r\" | grep -q 200 && echo \"\$r\" | grep -q 000"
check "otra IP de internet sigue viendo la web" "el límite debe ser por IP de origen (ip saddr)" \
  bash -c "podman exec rl-web curl -s --max-time 3 http://198.51.100.2/ | grep -q 'Hola desde srv'"
check "existe la lista de bloqueo con caducidad (set bloqueados)" "paso 6:  nft add set inet filtro bloqueados '{ type ipv4_addr; flags timeout; }'" \
  bash -c "podman exec rl-router nft list set inet filtro bloqueados | grep -q timeout"
check "wan_dmz descarta lo que viene de @bloqueados" "paso 6:  nft insert rule inet filtro wan_dmz ip saddr @bloqueados drop" \
  bash -c "podman exec rl-router nft list chain inet filtro wan_dmz | grep -q 'ip saddr @bloqueados drop'"
check "el firewall del 03 sigue en pie" "bash scripts/escenario.sh 04 y repite el ejercicio" cant_ping srv 10.10.1.10
check "guardaste las reglas en exercises/05-conntrack/router.nft" "paso 7:  podman cp rl-router:/etc/router.nft exercises/05-conntrack/router.nft" \
  bash -c "grep -q '@ritmo' '$F' && grep -q 'limit rate 10/second' '$F'"
summary
