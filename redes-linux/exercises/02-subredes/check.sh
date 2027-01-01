#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
R="$(dirname "$0")/respuestas.txt"
if pre_mode; then
  title "02 · Antes de empezar"
  pre_podman
  pre_image
  pre_python
  pre_no_red rl-lan
  pre_no_equipo pc1
  pre_done
fi

title "02 · Direcciones y subredes"
check "existe respuestas.txt" "paso 7:  cp exercises/02-subredes/respuestas.plantilla exercises/02-subredes/respuestas.txt" file_exists "$R"
# normaliza: minúsculas, sin espacios ni "/" inicial, sin tildes en "sí"
norm() { local s=${1,,}; sed 's/^\///; s/í/i/g; s/[[:space:]]//g' <<<"$s"; }
ok() { [[ -n $1 && "$(norm "$1")" == "$(norm "$2")" ]]; }
# Las respuestas correctas se calculan (no están escritas aquí): mira solution/ si te atascas
mapfile -t SOL < <(python3 - <<'PY'
import ipaddress as i
a = i.ip_interface("192.168.10.77/26").network
print(a.network_address); print(a.broadcast_address); print(a.num_addresses - 2)
print(i.ip_network("0.0.0.0/20").netmask)
print(i.ip_network("0.0.0.0/255.255.255.248").prefixlen)
print("si" if i.ip_interface("10.10.1.20/25").network == i.ip_interface("10.10.1.200/25").network else "no")
print(next(x for x in ("172.15.3.1", "172.20.5.1", "192.169.1.1") if i.ip_address(x).is_private))
print(list(i.ip_network("10.20.0.0/24").subnets(new_prefix=26))[2])
print(max(p for p in range(33) if 2 ** (32 - p) - 2 >= 500))
print("link-local" if i.ip_address("169.254.10.20").is_link_local else "?")
PY
)
preg=(red_a broadcast_a equipos_26 mascara_20 prefijo_248 misma_red privada tercera prefijo_500 tipo_169)
pista=("bits de equipo a 0 (paso 3)" "bits de equipo a 1 (paso 3)" "2^(32-26) - 2" "20 unos y 12 ceros, en 4 octetos"
       "cuenta los unos de 248 en binario: 11111000" "¿qué bloque de 128 le toca a cada una?" "repasa el rango 172.16.0.0/12 (paso 5)"
       "bloques de 64: la primera empieza en .0" "cada bit menos duplica: /24 = 254, /23 = …" "tabla del paso 5")
for n in "${!preg[@]}"; do
  r=$(respuesta "$R" "${preg[$n]}")
  check "$((n + 1)). ${preg[$n]} = ${r:-?}" "${pista[$n]}" ok "$r" "${SOL[$n]}"
done

title "02 · El equipo"
check "pc1 está encendido" "paso 1:  bash scripts/equipo.sh pc1 rl-lan" equipo_running pc1
check "pc1 tiene 10.10.1.77/26 en eth0" "paso 4 (al final vuelve a /26):  ip addr add 10.10.1.77/26 dev eth0" has_addr pc1 10.10.1.77/26 eth0
check "pc1 ya no tiene la /24 de la prueba" "ip addr del 10.10.1.77/24 dev eth0" bash -c "! podman exec rl-pc1 ip -o addr show dev eth0 | grep -qw 'inet 10.10.1.77/24'"
summary
