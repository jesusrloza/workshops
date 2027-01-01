#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "06 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 05
  check "nada escucha aún en el puerto 80 de srv" "quedó de antes:  podman exec rl-srv pkill httpd" bash -c "! podman exec rl-srv ss -Hltn 'sport = :80' | grep -q ."
  pre_done
fi

title "06 · TCP y UDP"
check "srv escucha en TCP 80 (httpd)" "paso 1:  podman exec rl-srv httpd -p 80 -h /www" listening srv tcp 80
check "srv escucha en UDP 5000 (eco)" "paso 1:  podman exec -d rl-srv socat udp-listen:5000,fork exec:cat" listening srv udp 5000
check "pc1 recibe la web de srv" "¿existe /www/index.html en srv? (paso 1)" \
  bash -c "podman exec rl-pc1 curl -s --max-time 3 http://10.10.2.10/ | grep -q 'Hola desde srv'"
check "el eco UDP devuelve lo que se le envía" "paso 6:  echo hola | nc -u -w1 10.10.2.10 5000" \
  bash -c "podman exec rl-pc1 sh -c 'echo eco-check | nc -u -w1 10.10.2.10 5000' | grep -q eco-check"
check "la captura del paso 4 tiene el handshake (SYN y SYN-ACK)" "repite el paso 4: tcpdump en srv escribiendo /tmp/hs.pcap y después el curl" \
  bash -c "podman exec rl-srv tcpdump -nr /tmp/hs.pcap 2>/dev/null | grep -q 'Flags \[S\.\]'"
check "… y el RESET del puerto cerrado" "en el paso 4, el curl al puerto 81 con la captura en marcha" \
  bash -c "podman exec rl-srv tcpdump -nr /tmp/hs.pcap 2>/dev/null | grep -q 'Flags \[R\.\]'"
check "el router ya no tiene la tabla 'filtro' (paso 7)" "podman exec rl-router nft delete table ip filtro" no_nft_table router filtro
summary
