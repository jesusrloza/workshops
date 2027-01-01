#!/usr/bin/env bash
# Calcula los valores reales de tu máquina (lo usan check.sh y la solución).
# Uso: source exercises/01-tu-maquina/mi-red.sh;  mi_interfaz, mi_gateway…
mi_interfaz()   { ip -4 route show default | awk '{for (i=1;i<NF;i++) if ($i=="dev") {print $(i+1); exit}}'; }
mi_gateway()    { ip -4 route show default | awk '{for (i=1;i<NF;i++) if ($i=="via") {print $(i+1); exit}}'; }
mi_cidr()       { ip -4 -o addr show dev "$(mi_interfaz)" 2>/dev/null | awk '{print $4; exit}'; }
mi_ip()         { mi_cidr | cut -d/ -f1; }
mi_prefijo()    { mi_cidr | cut -d/ -f2; }
mi_mac_gateway(){ local gw; gw=$(mi_gateway); [[ -n $gw ]] || return
                  ip neigh show "$gw" | grep -q lladdr || ping -c1 -W1 "$gw" >/dev/null 2>&1
                  ip neigh show "$gw" | awk '{for (i=1;i<NF;i++) if ($i=="lladdr") {print $(i+1); exit}}'; }
# Todos los DNS que puede usar: el resolvedor local y los de resolvectl / resolv.conf
mis_dns()       { { awk '/^nameserver/ {print $2}' /etc/resolv.conf; resolvectl dns 2>/dev/null | tr ' ' '\n'; } |
                  grep -E '^[0-9a-fA-F.:]+$' | grep -E '[.:]' | sort -u; }
# Puertos TCP que solo escuchan en loopback
mis_puertos_locales() { ss -Htln | awk '{print $4}' | grep -E '^(127\.|\[::1\])' | sed 's/.*://' | sort -un; }
