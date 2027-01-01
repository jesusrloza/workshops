#!/usr/bin/env bash
# Crea un "equipo" del laboratorio: un contenedor rl-NOMBRE conectado a una o varias redes.
# Uso: bash scripts/equipo.sh [--frr] NOMBRE RED[:INTERFAZ] [RED[:INTERFAZ]…]
#   bash scripts/equipo.sh pc1 rl-lan                  → pc1 con la interfaz eth0 en rl-lan
#   bash scripts/equipo.sh router rl-lan:lan rl-dmz:dmz → router con las interfaces lan y dmz
#   --frr: el equipo podrá correr FRR (ejercicio 13), que exige la capacidad SYS_ADMIN al arrancar
#   RL_IMAGE=…: otra imagen (Seguridad de redes usa localhost/rl-sec:1); por defecto localhost/rl-net:1
# Imprime el comando de Podman que ejecuta (es el del ejercicio 00b, paso 4).
set -euo pipefail
usage() { sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1; }
caps=NET_ADMIN,NET_RAW
# Rootless, SYS_ADMIN solo vale dentro del espacio de usuario del contenedor, no en tu máquina
[[ ${1:-} == --frr ]] && { caps+=,SYS_ADMIN; shift; }
name=${1:-}; [[ -n $name && $# -ge 2 ]] || usage
shift
nets=() i=0
for r in "$@"; do
  net=${r%%:*}; ifc=eth$i
  [[ $r == *:* ]] && ifc=${r#*:}
  podman network exists "$net" || { echo "No existe la red $net. Créala con:  bash scripts/red.sh $net" >&2; exit 1; }
  nets+=(--network "$net:interface_name=$ifc"); i=$((i + 1))
done
cmd=(podman run -d --name "rl-$name" --hostname "$name" --cap-add "$caps"
     --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none "${nets[@]}" "${RL_IMAGE:-localhost/rl-net:1}")
printf '+ %s\n' "${cmd[*]}"
"${cmd[@]}" >/dev/null
echo "✔ equipo $name listo. Entra con:  podman exec -it rl-$name sh"
