#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "12 · Antes de empezar"
  pre_podman
  pre_image
  pre_no_equipo caja
  pre_done
fi

caja()   { podman exec rl-caja "$@"; }
hay_ns() { caja ip netns list | grep -qw "$1"; }
# en_vlan PUERTO VID   → el puerto del switch es de acceso (PVID, sin etiqueta) a esa VLAN
en_vlan() { caja bridge vlan show dev "$1" | grep -qE "(^|[[:space:]])$2 PVID Egress Untagged"; }
# trunk PUERTO VID   → el puerto lleva esa VLAN etiquetada
trunk()  { caja bridge vlan show dev "$1" | grep -E "(^|[[:space:]])$2([[:space:]]|$)" | grep -qv Untagged; }
ll_c()   { caja ns c ip -6 -o addr show dev eth0 scope link 2>/dev/null | awk '{print $4}' | cut -d/ -f1; }

title "12 · La red a mano"
check "la caja rl-caja está encendida" "paso 1:  podman run -d --name rl-caja … (ver la guía)" equipo_running caja
check "existe la orden ns en la caja" "paso 1:  podman cp exercises/12-red-a-mano/ns rl-caja:/usr/local/bin/ns" caja test -x /usr/local/bin/ns
for e in a b c d r; do
  check "existe el namespace $e" "pasos 3 y 5:  ip netns add $e" hay_ns $e
done
check "el switch br0 filtra por VLAN" "paso 4:  ip link set br0 type bridge vlan_filtering 1" \
  bash -c "[[ \$(podman exec rl-caja cat /sys/class/net/br0/bridge/vlan_filtering) == 1 ]]"
check "pa y pb en la VLAN 10" "paso 4:  bridge vlan add dev pa vid 10 pvid untagged (y pb)" bash -c "$(declare -f caja en_vlan); en_vlan pa 10 && en_vlan pb 10"
check "pc y pd en la VLAN 20" "paso 4:  bridge vlan add dev pc vid 20 pvid untagged (y pd)" bash -c "$(declare -f caja en_vlan); en_vlan pc 20 && en_vlan pd 20"
check "pr es un trunk con las VLAN 10 y 20 etiquetadas" "paso 5:  bridge vlan add dev pr vid 10 (y 20)" bash -c "$(declare -f caja trunk); trunk pr 10 && trunk pr 20"
check "a llega a b (misma VLAN)" "¿tienen IP? paso 3" caja ns a ping -c1 -W2 10.0.10.2
check "a no ve a c en capa 2 (VLAN distinta)" "¿quitaste la VLAN 1 de los puertos? paso 4" \
  bash -c "l=$(ll_c); [[ -n \$l ]] && ! podman exec rl-caja ns a ping -c1 -W1 \$l%eth0"
check "el router r reenvía" "paso 5:  ns r sysctl -w net.ipv4.ip_forward=1" \
  bash -c "[[ \$(podman exec rl-caja ns r cat /proc/sys/net/ipv4/ip_forward) == 1 ]]"
check "a llega a c a través del router (TTL 63)" "paso 5: subinterfaces en r y rutas por defecto en a y c" \
  bash -c "podman exec rl-caja ns a ping -c1 -W2 10.0.20.3 | grep -q ttl=63"
summary
