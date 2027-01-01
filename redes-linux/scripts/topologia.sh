#!/usr/bin/env bash
# Muestra la red del laboratorio: qué equipos hay, sus interfaces, IPs y rutas por defecto, y qué hay en cada red.
# Uso: bash scripts/topologia.sh
set -u
L=lab.workshop=redes-linux
mapfile -t eqs < <(podman ps --filter label=$L --format '{{.Names}}' | sort)
if (( ${#eqs[@]} == 0 )); then echo "No hay equipos encendidos."; else
  printf '%-10s %-10s %-6s %s\n' EQUIPO INTERFAZ ESTADO "IPv4"
  for c in "${eqs[@]}"; do
    e=${c#rl-}; first=1
    while read -r ifc st addrs; do
      ifc=${ifc%%@*}; [[ $ifc == lo ]] && continue
      printf '%-10s %-10s %-6s %s\n' "$( ((first)) && echo "$e")" "$ifc" "$st" "$(tr ' ' '\n' <<<"$addrs" | grep -v '^fe80' | grep -v : | xargs)"
      first=0
    done < <(podman exec "$c" ip -br addr 2>/dev/null)
    gw=$(podman exec "$c" ip -4 route show default 2>/dev/null | awk '{print $3; exit}')
    fw=$(podman exec "$c" cat /proc/sys/net/ipv4/ip_forward 2>/dev/null)
    extra=""; [[ -n $gw ]] && extra="ruta por defecto → $gw"; [[ $fw == 1 ]] && extra="${extra:+$extra · }reenvía (ip_forward=1)"
    [[ -n $extra ]] && printf '%-10s %s\n' "" "↳ $extra"
  done
fi
echo
mapfile -t nets < <(podman network ls --filter label=$L --format '{{.Name}}' | sort)
(( ${#nets[@]} )) || { echo "No hay redes del taller."; exit 0; }
printf '%-10s %s\n' RED EQUIPOS
for n in "${nets[@]}"; do
  printf '%-10s %s\n' "$n" "$(podman ps --filter network="$n" --format '{{.Names}}' | sed 's/^rl-//' | sort | xargs)"
done
