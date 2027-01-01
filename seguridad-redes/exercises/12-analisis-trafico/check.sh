#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
R="$(dirname "$0")/hallazgos.txt"
if pre_mode; then
  title "12 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 11
  check "pc1 navega por el proxy (ejercicio 10)" "bash scripts/escenario.sh 11" \
    bash -c "podman exec rl-pc1 curl -s --max-time 3 -x http://10.10.1.254:3128 -o /dev/null -w '%{http_code}' http://www.ejemplo.org/ | grep -q 200"
  check "el router tiene tshark" "ejercicio 01, paso 1: reconstruye la imagen" podman exec rl-router tshark -v
  pre_done
fi

T() { podman exec rl-router tshark -r /tmp/oficina.pcapng "$@" 2>/dev/null; }
title "12 · Análisis de tráfico"
check "existe la captura /tmp/oficina.pcapng en el router" "paso 1: tshark -i wan -i lan -a duration:60 -w /tmp/oficina.pcapng" \
  podman exec rl-router test -s /tmp/oficina.pcapng
check "la captura tiene las dos interfaces, wan y lan" "paso 1: dos -i" \
  bash -c "podman exec rl-router capinfos -I /tmp/oficina.pcapng | grep -q 'Name = wan' && podman exec rl-router capinfos -I /tmp/oficina.pcapng | grep -q 'Name = lan'"
check "en la captura está el incidente (el escaneo y el túnel DNS)" "paso 1: lanza trafico.sh justo antes de capturar" \
  bash -c "$(declare -f T); [ \$(T -Y 'tcp.flags.syn == 1 && tcp.flags.ack == 0 && ip.src == 198.51.100.66' | wc -l) -ge 1000 ] && T -Y 'dns.qry.name contains \"cdn-fotos\"' | grep -q ."

check "existe hallazgos.txt" "paso 7:  cp exercises/12-analisis-trafico/hallazgos.plantilla exercises/12-analisis-trafico/hallazgos.txt" file_exists "$R"
# Minúsculas, sin espacios ni comillas ni unidades, y las listas ordenadas: "443, 80" y "80,443" valen lo mismo
norm() { tr 'A-Z' 'a-z' <<<"$1" | tr -d ' "' | sed 's/s$//; s/segundos$//' | tr ',' '\n' | sort | paste -sd,; }
ok() { local v; v=$(respuesta "$R" "$1"); [[ -n $v && "$(norm "$v")" == "$(norm "$2")" ]]; }
check "1. la IP que escanea"                 "paso 3: -z conv,ip y los SYN sin ACK" ok ip_escaneo 198.51.100.66
check "2. los puertos que contestaron"        "paso 3: SYN/ACK hacia el atacante" ok puertos_abiertos 80,443
check "3. el equipo de la fuerza bruta"       "paso 4: la IP está en las concesiones del DHCP; busca su MAC" ok equipo_fuerza_bruta pc3
check "4. cuántas conexiones SSH"             "paso 4: -z conv,tcp,'tcp.port == 22'" ok intentos_ssh 15
check "5. el equipo del túnel DNS"            "paso 5: consultas DNS en la lan" ok equipo_tunel pc2
check "6. el dominio del túnel"               "paso 5: agrupa por los dos últimos niveles" ok dominio_tunel cdn-fotos.example
check "7. cuántas personas salieron"          "paso 5: decodifica con xxd -r -p" ok registros_filtrados 4
check "8. el equipo que hace de baliza"       "paso 6: intervalos entre SYN al proxy" ok equipo_baliza pc2
check "9. cada cuántos segundos"              "paso 6" ok periodo_baliza 5
summary
