#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "10 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 09
  check "pc1 sale a internet (ejercicio 03)" "bash scripts/escenario.sh 09" \
    bash -c "podman exec rl-pc1 curl -s --max-time 3 http://www.ejemplo.org/ | grep -q 'Bienvenido'"
  check "web abre la web de srv por la IP pública (ejercicio 04)" "bash scripts/escenario.sh 09" \
    bash -c "podman exec rl-web curl -s --max-time 3 http://198.51.100.2/ | grep -q 'Hola desde srv'"
  pre_done
fi

proxy() { podman exec rl-pc1 curl -s --max-time 5 -x http://10.10.1.254:3128 -o /dev/null -w '%{http_code}' "$1"; }
publica() { podman exec rl-web curl -s --max-time 5 --cacert /root/oficina-ca.crt --resolve www.oficina.lab:443:198.51.100.2 "$@"; }

title "10 · Proxy y proxy inverso"
check "Squid escucha en 10.10.1.254:3128 (y no en la wan)" "paso 2:  squid -f /etc/squid/oficina.conf  en el router" \
  bash -c "podman exec rl-router netstat -tln | grep -q ' 10.10.1.254:3128 ' && ! podman exec rl-router netstat -tln | grep -q ' 0.0.0.0:3128 '"
check "pc1 navega por el proxy" "paso 2:  curl -x http://10.10.1.254:3128 http://www.ejemplo.org/" \
  bash -c "$(declare -f proxy); [ \$(proxy http://www.ejemplo.org/) = 200 ]"
check "pc1 ya no sale directo a la web de internet" "paso 3: la cadena lan_wan con  tcp dport { 80, 443 } reject" \
  bash -c "! podman exec rl-pc1 curl -s --max-time 3 -o /dev/null http://www.ejemplo.org/"
check "pc1 sigue haciendo ping a internet" "paso 3: lan_wan termina en accept" can_ping pc1 198.51.100.80
check "el proxy bloquea los .exe por HTTP" "paso 4: acl ejecutables urlpath_regex" \
  bash -c "$(declare -f proxy); [ \$(proxy http://www.ejemplo.org/descargas/programa.exe) = 403 ]"
check "el registro del proxy apunta quién pidió qué" "paso 2: access_log en /var/log/squid/access.log" \
  bash -c "podman exec rl-router grep -q '10.10.1.10 TCP_DENIED/403 .* GET http://www.ejemplo.org/descargas/programa.exe' /var/log/squid/access.log"
check "la aplicación de srv solo escucha en 127.0.0.1:8081" "paso 5:  httpd -p 127.0.0.1:8081 -h /www" \
  bash -c "podman exec rl-srv netstat -tln | grep -q ' 127.0.0.1:8081 ' && ! podman exec rl-srv netstat -tlnp | grep httpd | grep -vq ' 127.0.0.1:'"
check "nginx redirige HTTP a HTTPS" "paso 5: el server del puerto 80 con  return 301" \
  bash -c "podman exec rl-web curl -s --max-time 3 -o /dev/null -w '%{http_code}' http://198.51.100.2/ | grep -q 301"
check "desde internet, HTTPS verificado llega a la aplicación" "paso 6: proxy_pass http://127.0.0.1:8081" \
  bash -c "$(declare -f publica); publica https://www.oficina.lab/ | grep -q 'Hola desde srv'"
check "nginx añade HSTS" "paso 5: add_header Strict-Transport-Security" \
  bash -c "$(declare -f publica); publica -I https://www.oficina.lab/ | grep -qi '^strict-transport-security'"
check "nginx no dice su versión" "server_tokens off (ya viene en el nginx.conf de Alpine)" \
  bash -c "$(declare -f publica); publica -I https://www.oficina.lab/ | grep -qi '^server: nginx\s*$'"
summary
