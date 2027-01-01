# Soluciones · 03

**1.**
```console
$ podman exec rl-srv ping -c1 -W1 198.51.100.80 | grep transmitted
1 packets transmitted, 0 received, 100% packet loss, time 0ms
$ podman exec rl-router nft add rule inet filtro dmz_wan icmp type echo-request accept
$ podman exec rl-srv ping -c1 -W1 198.51.100.80 | grep transmitted
1 packets transmitted, 1 received, 0% packet loss, time 0ms
```
La regla va en `dmz_wan`, la cadena de esa casilla: solo se aplica a lo que va de la DMZ a internet. El ping de la DMZ a la LAN sigue sin pasar, porque esa pareja no está en el mapa y nunca llega a `dmz_wan`. La respuesta del ping entra por `established`.

**2.**
```console
$ podman exec rl-router nft add chain inet filtro dmz_lan
$ podman exec rl-router nft add rule inet filtro dmz_lan log prefix '"ALERTA-dmz-a-lan "' group 1 drop
$ podman exec rl-router nft add element inet filtro zonas '{ "dmz" . "lan" : jump dmz_lan }'
$ podman exec -d rl-srv sh -c 'sleep 2; nmap -n -Pn -p 22,445 10.10.1.20' >/dev/null
$ podman exec rl-router tcpdump -c 2 -U -ni nflog:1 -w /tmp/alerta.pcap 2>/dev/null
$ podman exec rl-router tshark -r /tmp/alerta.pcap -T fields -e nflog.prefix -e ip.src -e ip.dst -e tcp.dstport
ALERTA-dmz-a-lan 	10.10.2.10	10.10.1.20	22
ALERTA-dmz-a-lan 	10.10.2.10	10.10.1.20	445
```
Ahora la casilla DMZ → LAN existe, y lo que hace es apuntar con su prefijo y descartar en la misma regla (`log … drop`: primero apunta y luego decide). El resultado para `srv` es el mismo que antes, pero en el log ya no se mezcla con el ruido de internet. Un sistema de logs (o FortiAnalyzer, en la fase 4) puede buscar ese prefijo y avisar: es la diferencia entre registrar y **detectar**.

**3.**
```console
$ podman exec rl-router nft add chain inet filtro lan_wan
$ podman exec rl-router nft add rule inet filtro lan_wan icmp type echo-request accept
$ podman exec rl-router nft add rule inet filtro lan_wan tcp dport '{ 80, 443 }' accept
$ podman exec rl-router nft add element inet filtro zonas '{ "lan" . "wan" : jump lan_wan }'
Error: Could not process rule: File exists
add element inet filtro zonas { "lan" . "wan" : jump lan_wan }
                                ^^^^^^^^^^^^^
$ podman exec rl-router nft delete element inet filtro zonas '{ "lan" . "wan" }'
$ podman exec rl-router nft add element inet filtro zonas '{ "lan" . "wan" : jump lan_wan }'
$ podman exec rl-pc1 dig +short www.ejemplo.org
198.51.100.80
$ podman exec rl-pc1 dig +short +time=2 +tries=1 @198.51.100.80 www.ejemplo.org
;; communications error to 198.51.100.80#53: timed out
;; no servers could be reached
$ podman exec rl-pc1 curl -s http://www.ejemplo.org/
Bienvenido a internet
$ podman exec rl-pc1 ping -c1 -W1 198.51.100.80 | grep transmitted
1 packets transmitted, 1 received, 0% packet loss, time 0ms
```
El DNS funciona porque **no atraviesa el router**: `pc1` le pregunta al router (`10.10.1.254`, que entra por `input`), y es el router quien pregunta a internet (sale por `output`). Ninguno de los dos pasa por `forward`. Lo que deja de funcionar es preguntar **directamente** a un DNS de fuera, y cualquier otro protocolo (SSH, correo, NTP…).

Es una medida habitual: si la LAN solo puede usar el DNS de la oficina, un malware que intente usar su propio servidor DNS, o esconder datos en consultas DNS (lo verás en el 12), choca con el firewall o deja rastro en el log del resolvedor. Para dejarlo como estaba:

```console
$ podman exec rl-router nft delete element inet filtro zonas '{ "lan" . "wan" }'
$ podman exec rl-router nft add element inet filtro zonas '{ "lan" . "wan" : accept }'
```

**4.**
```console
$ podman exec -it rl-router sh
router:/# nft add chain inet filtro entrada '{ type filter hook input priority filter; policy accept; }'
router:/# nft add rule inet filtro entrada ct state established,related accept
router:/# nft add rule inet filtro entrada ct state invalid drop
router:/# nft add rule inet filtro entrada iifname lo accept
router:/# nft add rule inet filtro entrada meta l4proto ipv6-icmp accept
router:/# nft add rule inet filtro entrada iifname lan icmp type echo-request accept
router:/# nft add rule inet filtro entrada iifname lan udp dport '{ 53, 67 }' accept
router:/# nft add rule inet filtro entrada iifname lan tcp dport 53 accept
router:/# nft add rule inet filtro entrada log prefix '"router-descarta "' group 1
router:/# nft chain inet filtro entrada '{ policy drop; }'
router:/# exit
$ podman exec rl-atacante ip route add 10.10.0.0/16 via 198.51.100.2
$ podman exec rl-atacante nmap -n -sn -PE 10.10.1.10,20,254 10.10.2.10,254 | tail -1
Nmap done: 5 IP addresses (0 hosts up) scanned in 2.06 seconds
$ podman exec rl-atacante ip route del 10.10.0.0/16 via 198.51.100.2
$ podman exec rl-pc1 dig +short www.oficina.lab www.ejemplo.org
srv.oficina.lab.
10.10.2.10
198.51.100.80
$ podman exec rl-pc3 udhcpc -i eth0 -n -q 2>&1 | tail -2
udhcpc: broadcasting select for 10.10.1.112, server 10.10.1.254
udhcpc: lease of 10.10.1.112 obtained from 10.10.1.254, lease time 3600
$ podman exec rl-pc1 ping -c1 -W1 10.10.1.254 | grep transmitted
1 packets transmitted, 1 received, 0% packet loss, time 0ms
$ podman exec rl-srv ping -c1 -W1 10.10.2.254 | grep transmitted
1 packets transmitted, 0 received, 100% packet loss, time 0ms
```
Es el firewall de host del 02, ahora en el router. Lo que el router ofrece solo existe en la `lan` (el DNS del 09 y el DHCP del 08, `ss -ulnp`), así que todo lleva `iifname lan`. Las consultas que el router hace a `srv` (lo de `oficina.lab`) y a internet las inicia él, así que sus respuestas entran por `established`.

`srv` ya no puede hacer ping a su puerta de enlace. Es lo que se pidió, aunque para diagnosticar quizá quieras permitirlo (`iifname dmz icmp type echo-request accept`). La DMZ no necesita nada más del router: `srv` no usa su DNS.

Ojo al orden en un firewall real: si administras el router por SSH, la regla que te deja entrar va **antes** del `policy drop`. Si no, te quedas fuera. En FortiGate pasa lo mismo con el acceso de administración de cada interfaz (`set allowaccess`).
