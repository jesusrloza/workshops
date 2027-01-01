# Soluciones · 04

**1.**
```console
$ podman exec rl-router nft add rule ip nat prerouting ip daddr 198.51.100.2 tcp dport 8080 dnat to 10.10.2.10:80
$ podman exec rl-web curl -s http://198.51.100.2:8080/
Hola desde srv
$ podman exec rl-pc1 curl -sS --max-time 3 http://10.10.2.10:8080/
curl: (28) Connection timed out after 3001 milliseconds
```
El 8080 solo existe en la dirección pública: el router lo convierte en el 80 antes de que lo vea nadie más. A `10.10.2.10:8080` no lo traduce nadie, así que la casilla LAN → DMZ lo descarta (solo acepta el 80 y el 443), y aunque pasara, el firewall de `srv` también lo haría. Desde la LAN, `http://198.51.100.2:8080/` sí funciona, por el hairpin del paso 5.

Se usa para publicar un servicio en un puerto distinto del que escucha, o varios servidores internos en una sola IP pública, cada uno en su puerto.

**2.**
```console
$ podman exec rl-router nft flush chain inet filtro wan_dmz
$ podman exec rl-router nft add rule inet filtro wan_dmz ct status dnat tcp dport 80 accept
$ podman exec rl-router nft add rule inet filtro wan_dmz ct status dnat ip saddr 198.51.100.80 tcp dport 443 accept
$ podman exec rl-web curl -sk https://198.51.100.2/
Hola desde srv
$ podman exec rl-atacante curl -skS --max-time 3 https://198.51.100.2/
curl: (28) Connection timed out after 3002 milliseconds
$ podman exec rl-atacante curl -s http://198.51.100.2/
Hola desde srv
$ podman exec rl-pc1 curl -sk https://198.51.100.2/
Hola desde srv
```
El NAT sigue traduciendo el 443 para todos: lo que decide quién pasa es el **filtro**, y ese es su sitio. Así, la tabla de NAT dice *qué* se publica y la de filtro *para quién*, como en FortiGate, donde el VIP dice qué se publica y la política dice quién lo usa. Al atacante se le traduce la conexión, pero `wan_dmz` no la acepta, vuelve a `reenvio` y acaba en el log y el `drop`. La oficina sigue usándolo porque su conexión pasa por otra casilla, `lan . dmz`.

Además, la casilla ya no acepta «todo lo que publique el NAT», sino una lista concreta. Si alguien publica un servicio nuevo por error, el filtro no lo deja pasar.

**3.** (con el reto 2 hecho)
```console
$ podman exec rl-router nft add chain inet filtro traza '{ type filter hook prerouting priority raw; }'
$ podman exec rl-router nft add rule inet filtro traza ip saddr 198.51.100.66 tcp dport 443 tcp flags syn meta nftrace set 1
$ podman exec -d rl-atacante sh -c 'sleep 1; curl -sk --max-time 2 https://198.51.100.2/'
5d0e341b20530af10ae36f9baf2c4444668ef9c1d5941b22c5cd3c7b2876fbf2
$ podman exec rl-router timeout 4 nft monitor trace
trace id a047e693 inet filtro traza packet: iif "wan" ether saddr a6:2d:d0:dc:66:82 ether daddr 6a:31:5b:d2:79:d0 ip saddr 198.51.100.66 ip daddr 198.51.100.2 ip dscp cs0 ip ecn not-ect ip ttl 64 ip id 1455 ip protocol tcp ip length 60 tcp sport 60714 tcp dport 443 tcp flags == syn tcp window 65480 
trace id a047e693 inet filtro traza rule ip saddr 198.51.100.66 tcp dport 443 tcp flags syn meta nftrace set 1 (verdict continue)
trace id a047e693 inet filtro traza policy accept 
trace id a047e693 ip nat prerouting packet: iif "wan" ether saddr a6:2d:d0:dc:66:82 ether daddr 6a:31:5b:d2:79:d0 ip saddr 198.51.100.66 ip daddr 198.51.100.2 ip dscp cs0 ip ecn not-ect ip ttl 64 ip id 1455 ip length 60 tcp sport 60714 tcp dport 443 tcp flags == syn tcp window 65480 
trace id a047e693 ip nat prerouting rule ip daddr 198.51.100.2 tcp dport { 80, 443 } dnat to 10.10.2.10 (verdict accept)
trace id a047e693 inet filtro reenvio packet: iif "wan" oif "dmz" ether saddr a6:2d:d0:dc:66:82 ether daddr 6a:31:5b:d2:79:d0 ip saddr 198.51.100.66 ip daddr 10.10.2.10 ip dscp cs0 ip ecn not-ect ip ttl 63 ip id 1455 ip protocol tcp ip length 60 tcp sport 60714 tcp dport 443 tcp flags == syn tcp window 65480 
trace id a047e693 inet filtro reenvio rule iifname . oifname vmap @zonas (verdict jump wan_dmz)
trace id a047e693 inet filtro reenvio rule log prefix "fw-descarta " group 1 (verdict continue)
trace id a047e693 inet filtro reenvio policy drop 
trace id 8045b19a inet filtro traza packet: iif "wan" ether saddr a6:2d:d0:dc:66:82 ether daddr 6a:31:5b:d2:79:d0 ip saddr 198.51.100.66 ip daddr 198.51.100.2 ip dscp cs0 ip ecn not-ect ip ttl 64 ip id 1456 ip protocol tcp ip length 60 tcp sport 60714 tcp dport 443 tcp flags == syn tcp window 65480 
…
$ podman exec rl-router nft delete chain inet filtro traza
```
Se lee de arriba abajo, un paquete por `trace id`:

1. **`traza`**: la marca, con el paquete tal como llega (`ip daddr 198.51.100.2`).
2. **`ip nat prerouting`**: el DNAT encaja y lo traduce.
3. **`inet filtro reenvio`**: el mismo paquete, ahora con **`ip daddr 10.10.2.10`** y con interfaz de salida (`oif "dmz"`), porque el NAT va antes que el filtro. El mapa salta a `wan_dmz`, ninguna regla de ahí lo acepta (no hay línea de `wan_dmz` con veredicto), vuelve, el `log` lo apunta y la política lo descarta.

El segundo `trace id` es el reintento del SYN. Cuando una regla «no funciona», esto dice exactamente dónde se pierde el paquete. Es el equivalente de `diagnose debug flow` en FortiGate. Borra la cadena `traza` al terminar: marcar paquetes cuesta, y con mucho tráfico el monitor se inunda.

**4.**
```console
$ podman exec rl-router ip addr add 198.51.100.3/24 dev wan
$ podman exec rl-router nft insert rule ip nat postrouting ip saddr 10.10.2.10 oifname wan snat to 198.51.100.3
$ podman exec rl-router nft add rule ip nat prerouting ip daddr 198.51.100.3 tcp dport '{ 80, 443 }' dnat to 10.10.2.10
$ podman exec rl-router nft list table ip nat
table ip nat {
	chain postrouting {
		type nat hook postrouting priority srcnat; policy accept;
		ip saddr 10.10.2.10 oifname "wan" snat to 198.51.100.3
		oifname "wan" masquerade
	}

	chain prerouting {
		type nat hook prerouting priority dstnat; policy accept;
		ip daddr 198.51.100.2 tcp dport { 80, 443 } dnat to 10.10.2.10
		ip daddr 198.51.100.2 tcp dport 8080 dnat to 10.10.2.10:80
		ip daddr 198.51.100.3 tcp dport { 80, 443 } dnat to 10.10.2.10
	}
}
$ podman exec -d rl-srv sh -c 'sleep 2; curl -s http://198.51.100.80/ >/dev/null'
d93b24e41e98a127f1bab2cb2dc5767118ac590a22e7ce7032b432399485f432
$ podman exec rl-web tcpdump -c 1 -ni eth0 'tcp dst port 80 and tcp[tcpflags] & tcp-syn != 0' 2>/dev/null
00:28:02.501398 IP 198.51.100.3.46236 > 198.51.100.80.80: Flags [S], seq 714788026, win 65280, options [mss 1360,sackOK,TS val 2967040738 ecr 0,nop,wscale 10], length 0
$ podman exec -d rl-pc1 sh -c 'sleep 2; curl -s http://198.51.100.80/ >/dev/null'
a9d13400a508af46a5b98345991acfca25e4a13dbabfbd1bc760fc58d8299fa0
$ podman exec rl-web tcpdump -c 1 -ni eth0 'tcp dst port 80 and tcp[tcpflags] & tcp-syn != 0' 2>/dev/null
00:28:04.678510 IP 198.51.100.2.51788 > 198.51.100.80.80: Flags [S], seq 3851370452, win 64240, options [mss 1460,sackOK,TS val 52815024 ecr 0,nop,wscale 10], length 0
$ podman exec rl-web curl -s http://198.51.100.3/
Hola desde srv
```
Las tres piezas:

- **La dirección en la `wan`**: sin ella, el router no contesta al ARP por `198.51.100.3` y nada le llega.
- **El DNAT** para entrar por la nueva IP.
- **El SNAT** para salir con ella. Va con `insert`, delante del `masquerade`: en NAT, la primera regla que encaja decide, y el `masquerade` encajaría también con `srv`.

`web` ve a `srv` como `198.51.100.3` y a la LAN como `198.51.100.2`. Es lo habitual con un servidor publicado: su IP de salida y la de entrada coinciden, así que un servicio externo que solo admita ciertas IPs (una API, un servidor de correo) puede reconocerlo. El `mss 1360` del SYN sale de la MTU 1400 de la DMZ (Redes Linux 05): 1400 menos 40 bytes de cabeceras IP y TCP.

Para dejarlo como al final de la guía: `bash scripts/escenario.sh 04`.
