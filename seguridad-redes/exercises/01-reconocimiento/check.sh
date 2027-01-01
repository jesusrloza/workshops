#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
R="$(dirname "$0")/hallazgos.txt"
if pre_mode; then
  title "01 · Antes de empezar"
  pre_podman
  check "existe la imagen de Redes Linux localhost/rl-net:1" \
    "constrúyela (Redes Linux, 00b):  podman build -t localhost/rl-net:1 ../redes-linux/rl-net/" image_exists localhost/rl-net:1
  pre_done
fi

title "01 · Reconocimiento"
check "existe la imagen $RL_IMAGE" "paso 1:  podman build -t $RL_IMAGE rl-sec/" image_exists "$RL_IMAGE"
for e in pc3 srv router atacante; do check "el equipo $e está encendido" "paso 1:  bash scripts/escenario.sh oficina" equipo_running $e; done
check "el atacante ya no tiene la ruta hacia la oficina" "paso 3, al final:  podman exec rl-atacante ip route del 10.10.0.0/16 via 198.51.100.2" \
  bash -c "! podman exec rl-atacante ip route get 10.10.1.10"
check "pc3 guardó el escaneo de srv en /root/srv.nmap" "paso 4:  nmap -n -p- 10.10.2.10 -oN /root/srv.nmap" \
  bash -c "podman exec rl-pc3 grep -q '443/tcp' /root/srv.nmap"
check "srv capturó el escaneo de pc3 (SYN y RST)" "paso 6: la captura con tcpdump -c 8 en srv, y el nmap mientras" \
  bash -c "podman exec rl-srv tcpdump -nr /tmp/escaneo.pcap 2>/dev/null | grep -q 'Flags \[R\]'"

check "existe hallazgos.txt" "paso 7:  cp exercises/01-reconocimiento/hallazgos.plantilla exercises/01-reconocimiento/hallazgos.txt" file_exists "$R"
# Minúsculas, sin espacios ni /tcp /udp, y la lista ordenada: "443, 80/tcp" y "80,443" valen lo mismo
norm() { tr 'A-Z' 'a-z' <<<"$1" | tr -d ' "' | sed 's#/tcp##g; s#/udp##g' | tr ',' '\n' | sort | paste -sd,; }
ok() { local v; v=$(respuesta "$R" "$1"); [[ -n $v && "$(norm "$v")" == "$(norm "$2")" ]]; }
ver=$(en srv dnsmasq --version 2>/dev/null | awk 'NR == 1 {print $3}')
check "1. equipos en la internet simulada"   "paso 2: nmap -sn sobre 198.51.100.0/24, y cuenta también al atacante" ok equipos_internet 3
check "2. puertos TCP de la IP pública"      "paso 2: nmap -n 198.51.100.2" ok tcp_router_wan 80
check "3. el puerto que engaña a nmap -sn"   "paso 3: --reason, y la regla DNAT del router (nft list table ip nat)" ok puerto_culpable 80
check "4. equipos en la LAN"                 "paso 4: nmap -n -sn 10.10.1.0/24 desde pc3" ok equipos_lan 4
check "5. puertos TCP de srv"                "paso 4: el escaneo -p- que guardaste en /root/srv.nmap" ok tcp_srv 53,80,443
check "6. puertos UDP de srv"                "paso 4: nmap -sU; open no es lo mismo que closed" ok udp_srv 53,5000
check "7. programa y versión del DNS"        "paso 5: nmap -sV -p 53" ok version_dns "dnsmasq $ver"
check "8. nombres del certificado"           "paso 5: --script ssl-cert, la línea Subject Alternative Name" ok nombres_cert www.oficina.lab,srv.oficina.lab
summary
