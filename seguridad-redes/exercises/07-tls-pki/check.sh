#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
D="$(dirname "$0")"
if pre_mode; then
  title "07 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 06
  check "srv sirve HTTPS (Redes Linux 10)" "bash scripts/escenario.sh 06" bash -c "podman exec rl-srv ss -tln | grep -q ':443 '"
  check "pc1 entra en srv por SSH (ejercicio 06)" "bash scripts/escenario.sh 06" \
    bash -c "podman exec rl-pc1 ssh -o BatchMode=yes ana@srv.oficina.lab true"
  pre_done
fi

# El certificado que sirve srv en el puerto $1, visto desde pc1
servido() { podman exec rl-pc1 sh -c "openssl s_client -connect www.oficina.lab:$1 -servername www.oficina.lab </dev/null 2>/dev/null | openssl x509 -noout $2"; }

title "07 · TLS y PKI"
check "pc2 tiene la CA de la oficina (CA:TRUE)" "paso 2:  openssl req -x509 … -keyout ca.key -out ca.crt  en /root/ca de pc2" \
  bash -c "podman exec rl-pc2 openssl x509 -in /root/ca/ca.crt -noout -ext basicConstraints | grep -q 'CA:TRUE'"
check "la clave de la CA solo la lee root" "paso 2:  chmod 600 /root/ca/ca.key" \
  bash -c "podman exec rl-pc2 stat -c %a /root/ca/ca.key | grep -qx 600"
check "srv sirve un certificado firmado por la CA" "paso 3: firma la petición de srv y reinicia socat con el certificado nuevo" \
  bash -c "$(declare -f servido); servido 443 -issuer | grep -q 'CA de la oficina'"
check "el certificado vale para www.oficina.lab y caduca en menos de 100 días" "paso 3: servidor.ext con subjectAltName, y -days 90" \
  bash -c "$(declare -f servido); servido 443 '-ext subjectAltName' | grep -q 'DNS:www.oficina.lab' && ! servido 443 '-checkend 8640000' >/dev/null"
check "pc1 confía en la CA sin opciones (curl https://www.oficina.lab/)" "paso 4: añade ca.crt a /etc/ssl/certs/ca-certificates.crt de pc1" \
  bash -c "podman exec rl-pc1 curl -s --max-time 3 https://www.oficina.lab/ | grep -q 'Hola desde srv'"
check "el panel (8443) pide certificado de cliente" "paso 5: socat … verify=1,cafile=/etc/tls/ca.crt" \
  bash -c "! podman exec rl-pc1 curl -s --max-time 3 https://srv.oficina.lab:8443/ >/dev/null"
check "con el certificado de ana, el panel responde" "paso 5: /root/ana.crt firmado con cliente.ext (clientAuth)" \
  bash -c "podman exec rl-pc1 curl -s --max-time 3 --cert /root/ana.crt --key /root/ana.key https://srv.oficina.lab:8443/ | grep -q Panel"
check "guardaste ca.crt y www.crt en exercises/07-tls-pki/" "paso 6: los dos podman cp" \
  bash -c "podman cp '$D/ca.crt' rl-pc1:/tmp/ca-guardada.crt && podman cp '$D/www.crt' rl-pc1:/tmp/www-guardado.crt && podman exec rl-pc1 openssl verify -CAfile /tmp/ca-guardada.crt /tmp/www-guardado.crt"
summary
