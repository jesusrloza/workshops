#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "14 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 12
  check "nginx sirve la web de srv (ejercicio 10)" "bash scripts/escenario.sh 12" \
    bash -c "podman exec rl-pc1 curl -s --max-time 3 https://www.oficina.lab/ | grep -q 'Hola desde srv'"
  check "pc1 entra en srv por SSH (ejercicio 06)" "bash scripts/escenario.sh 12" \
    bash -c "podman exec rl-pc1 ssh -o BatchMode=yes ana@srv.oficina.lab true"
  check "pc1 tiene el certificado de ana (ejercicio 07)" "bash scripts/escenario.sh 12" \
    podman exec rl-pc1 test -s /root/ana.crt
  pre_done
fi

# ¿Está abierto el puerto $3 de $2 visto desde $1? (nmap: open, closed o filtered)
abierto() { podman exec "rl-$1" nmap -Pn -n -p "$3" "$2" 2>/dev/null | grep -q "^$3/tcp *open "; }
# Código HTTP de /admin/ de srv pedido desde $1, con las opciones de curl que sigan
admin() { podman exec "rl-$1" curl -sk --max-time 3 -o /dev/null -w '%{http_code}' "${@:2}" https://10.10.2.10/admin/; }

title "14 · Segmentación y zero trust"
check "pc1 tiene firewall de host con política drop" "paso 2:  nft -f /etc/pc1.nft  en pc1" \
  bash -c "podman exec rl-pc1 nft list chain inet filtro entrada | grep -q 'policy drop'"
check "pc3 ya no llega al SSH de pc1 (este-oeste)" "paso 2: en pc1, el 22 solo desde 10.10.2.10" \
  bash -c "$(declare -f abierto); ! abierto pc3 10.10.1.10 22"
check "el bastión sí: ana entra en pc1 con ssh -J desde casa" "paso 2: no cierres el 22 para 10.10.2.10" \
  podman exec rl-web ssh -o BatchMode=yes -o ConnectTimeout=5 -J ana@10.10.2.10 ana@10.10.1.10 true
check "pc3 ya no llega al SSH de srv (norte-sur)" "paso 3: en lan_dmz, el 22 solo para @admins" \
  bash -c "$(declare -f abierto); ! abierto pc3 10.10.2.10 22"
check "pc1 sí entra en srv por SSH" "paso 3: 10.10.1.10 en el set admins" \
  podman exec rl-pc1 ssh -o BatchMode=yes -o ConnectTimeout=5 ana@srv.oficina.lab true
check "pc3 sigue viendo la web de srv" "paso 3: lan_dmz acepta 80 y 443 para todos" \
  bash -c "podman exec rl-pc3 curl -sk --max-time 3 https://10.10.2.10/ | grep -q 'Hola desde srv'"
check "el panel ya no se publica aparte (8443)" "paso 4:  pkill -f '^socat openssl-listen:8443,'  en srv" \
  bash -c "! podman exec rl-srv netstat -tln | grep -q ':8443 '"
check "/admin/ con el certificado de ana: el panel" "paso 4: oficina-nginx.conf con ssl_verify_client optional y el map \$admin" \
  bash -c "podman exec rl-pc1 curl -s --max-time 3 --cert /root/ana.crt --key /root/ana.key https://www.oficina.lab/admin/ | grep -q Panel"
check "/admin/ desde pc1 sin certificado: 403" "paso 4: if (\$admin = 0) { return 403; }" \
  bash -c "$(declare -f admin); [ \"\$(admin pc1)\" = 403 ]"
check "/admin/ desde pc3: 403" "paso 4" \
  bash -c "$(declare -f admin); [ \"\$(admin pc3)\" = 403 ]"
summary
