#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "11 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 10
  check "nginx publica la web de srv por la IP pública (ejercicio 10)" "bash scripts/escenario.sh 10" \
    bash -c "podman exec rl-atacante curl -s --max-time 3 -o /dev/null -w '%{http_code}' http://198.51.100.2/ | grep -q 301"
  check "el router tiene Suricata (imagen rl-sec)" "ejercicio 01, paso 1: reconstruye la imagen" \
    podman exec rl-router suricata -V
  pre_done
fi

FAST=/var/log/suricata/fast.log
marca() { podman exec rl-router sh -c "wc -l < $FAST 2>/dev/null || echo 0"; }
# alertas nuevas desde la marca $1 (deja 2 s a Suricata para escribirlas)
nuevas() { sleep 2; podman exec rl-router sh -c "tail -n +$(( $1 + 1 )) $FAST"; }

title "11 · IDS con Suricata"
check "Suricata corre en el router" "paso 2:  suricata -c /etc/suricata/oficina.yaml --af-packet -D" \
  bash -c "podman exec rl-router suricatasc -c uptime | grep -q OK"
check "escucha la wan y la lan" "paso 1: af-packet en oficina.yaml" \
  bash -c "podman exec rl-router suricatasc -c iface-list | grep -q wan && podman exec rl-router suricatasc -c iface-list | grep -q lan"
check "las reglas de la oficina están en /etc/suricata/oficina.rules" "paso 5" \
  bash -c "podman exec rl-router grep -q 'sid:1000004' /etc/suricata/oficina.rules"

m=$(marca); podman exec rl-atacante ping -c 1 -W 1 198.51.100.2 >/dev/null; a=$(nuevas "$m")
check "un ping desde internet da la alerta 1000001" "paso 5: regla 1 (icmp, itype:8)" grep -q '1:1000001:' <<<"$a"
check "la regla GPL del ping está suprimida" "paso 6: suppress gen_id 1, sig_id 2100366 en threshold.config" \
  bash -c "! grep -q '1:2100366:' <<<\"\$1\"" _ "$a"

m=$(marca); podman exec rl-pc1 dig +time=2 +tries=1 juego.apuestas.example >/dev/null; a=$(nuevas "$m")
check "la consulta DNS de pc1 a apuestas da la alerta 1000002 con pc1 de origen" "paso 5: regla 2 (dns.query)" \
  grep -q '1:1000002:.*10\.10\.1\.10:' <<<"$a"

m=$(marca); podman exec rl-atacante curl -s --max-time 3 -o /dev/null http://198.51.100.2/admin/; a=$(nuevas "$m")
check "pedir /admin desde internet da la alerta 1000003" "paso 5: regla 3 (http.uri)" grep -q '1:1000003:' <<<"$a"

m=$(marca); podman exec rl-atacante nmap -sS -T4 -F -n -Pn 198.51.100.2 >/dev/null 2>&1; a=$(nuevas "$m")
check "un escaneo da una sola alerta 1000004, no cien" "paso 6: threshold:type both" \
  test "$(grep -c '1:1000004:' <<<"$a")" -eq 1
check "las reglas ET Open ven el User-Agent de sqlmap" "paso 3: las reglas del paquete" \
  bash -c "m=\$(podman exec rl-router sh -c 'wc -l < $FAST'); podman exec rl-atacante curl -s --max-time 3 -o /dev/null -A sqlmap/1.8 http://198.51.100.2/; sleep 2; podman exec rl-router tail -n +\$((m + 1)) $FAST | grep -q 'ET SCAN Sqlmap'"
summary
