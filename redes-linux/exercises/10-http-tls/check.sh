#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "10 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 09
  check "srv sirve la web (puerto 80)" "bash scripts/escenario.sh 09" listening srv tcp 80
  check "pc1 resuelve www.oficina.lab (ejercicio 09)" "bash scripts/escenario.sh 09" \
    bash -c "podman exec rl-pc1 getent hosts www.oficina.lab | grep -q 10.10.2.10"
  check "aún no hay HTTPS en srv" "quedó de antes:  podman exec rl-srv pkill socat" bash -c "! podman exec rl-srv ss -Hlnt 'sport = :443' | grep -q ."
  pre_done
fi

title "10 · HTTP y TLS"
check "srv tiene un certificado (/etc/tls/www.crt)" "paso 4: openssl req -x509 …" bash -c "podman exec rl-srv test -s /etc/tls/www.crt -a -s /etc/tls/www.key"
check "el certificado vale para www.oficina.lab (SAN)" "paso 4: ¿pusiste -addext subjectAltName=DNS:www.oficina.lab,…?" \
  bash -c "podman exec rl-srv openssl x509 -in /etc/tls/www.crt -noout -ext subjectAltName | grep -q 'DNS:www.oficina.lab'"
check "el certificado no ha caducado" "paso 4: vuelve a crearlo" bash -c "podman exec rl-srv openssl x509 -in /etc/tls/www.crt -noout -checkend 0 >/dev/null"
check "la clave privada solo la lee root" "podman exec rl-srv chmod 600 /etc/tls/www.key" \
  bash -c "[[ \$(podman exec rl-srv stat -c %a /etc/tls/www.key) == 600 ]]"
check "srv escucha HTTPS (TCP 443)" "paso 5: socat openssl-listen:443,…" listening srv tcp 443
check "srv presenta ese certificado en el 443" "¿apunta socat a /etc/tls/www.crt? (reto 3: vuelve a dejarlo)" bash -c \
  "[[ \$(podman exec rl-pc1 sh -c 'openssl s_client -connect 10.10.2.10:443 </dev/null 2>/dev/null | openssl x509 -noout -fingerprint') == \$(podman exec rl-srv openssl x509 -in /etc/tls/www.crt -noout -fingerprint) ]]"
check "pc1 tiene una copia del certificado (/root/www.crt)" "paso 8" bash -c "podman exec rl-pc1 test -s /root/www.crt"
check "pc1 abre https://www.oficina.lab verificando el certificado" "paso 8:  curl --cacert /root/www.crt https://www.oficina.lab/" \
  bash -c "podman exec rl-pc1 curl -s --max-time 3 --cacert /root/www.crt https://www.oficina.lab/ | grep -q 'Hola desde srv'"
summary
