# 08 · VPN con WireGuard

> **Objetivo:** sacar el SSH de internet. `ana` entrará en la oficina desde casa por un túnel cifrado de **WireGuard** que acaba en el router, y la IP pública dejará de publicar el 22. Después unirás la oficina con una **segunda sede** por otro túnel, como si entre las dos solo hubiera internet.

![Ana, desde casa (web), entra en la oficina por un túnel de WireGuard hasta el router: por internet solo viaja UDP cifrado, y dentro la zona vpn llega a la DMZ como la LAN. Un segundo túnel une el router con router2, de la sede 2. El atacante ya no ve el SSH, y el 51820 no le contesta](../../docs/assets/diagrams/vpn-wireguard.svg)

Sigues con la oficina del 07. En el 06, `ana` entraba desde casa (`web`) por el SSH que el router publica en `198.51.100.2`, y `srv` hacía de bastión. Funciona y solo acepta claves, pero el 22 queda a la vista de todo internet: cualquiera puede probar contraseñas, buscar fallos en `sshd` o, simplemente, apuntarse que ahí hay un servidor. Una **VPN** cambia la pregunta. En vez de «¿qué servicios enseño a internet?», pasa a ser «¿a quién dejo entrar en la red?». El único puerto abierto es el de la VPN, y no contesta a nadie que no tenga una clave autorizada.

## Antes de empezar

```console
$ bash exercises/08-vpn-wireguard/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 07` reconstruye la oficina con la PKI del 07.

## Pasos

### Paso 1 — El SSH publicado, visto desde fuera

```console
$ podman exec rl-atacante nmap -n -Pn -p 22,80,443 198.51.100.2
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-10 01:59 +0000
Nmap scan report for 198.51.100.2
Host is up (0.000043s latency).

PORT    STATE SERVICE
22/tcp  open  ssh
80/tcp  open  http
443/tcp open  https
MAC Address: 76:05:A5:2D:FC:57 (Unknown)

Nmap done: 1 IP address (1 host up) scanned in 0.11 seconds
$ podman exec rl-web ssh ana@198.51.100.2 hostname
srv
```

El atacante ve lo mismo que `ana`: un SSH abierto. La web (80 y 443) tiene que estar publicada, porque es para todo el mundo. El SSH no: es para una persona. Al acabar el ejercicio, el 22 desaparecerá de esta lista y `ana` seguirá entrando.

### Paso 2 — Las claves

WireGuard funciona como las claves de SSH del 06: cada extremo tiene un par de claves, y cada uno conoce la clave **pública** del otro. No hay usuarios, contraseñas ni certificados. Un par de claves es una identidad, y la lista de claves públicas que acepta el router es la lista de quién puede entrar.

```console
$ podman exec -it rl-router sh
router:/# umask 077; wg genkey | tee /etc/wireguard/router.key | wg pubkey > /etc/wireguard/router.pub
router:/# ls -l /etc/wireguard && cat /etc/wireguard/router.pub
total 8
-rw-------    1 root     root            45 Dec 10 01:59 router.key
-rw-------    1 root     root            45 Dec 10 01:59 router.pub
532HgfsMz7SLsA6MLZfm9vch1QBWIwaY28u++uuUKgg=
router:/# exit
$ podman exec -it rl-web sh
web:/# umask 077; wg genkey | tee /etc/wireguard/ana.key | wg pubkey > /etc/wireguard/ana.pub
web:/# cat /etc/wireguard/ana.pub
1Hi9bfiLOqpA9QUWs0NHrOqkjF0AsNB9fCEyo62Kn2A=
web:/# exit
```

`wg genkey` saca una clave privada al azar y `wg pubkey` calcula su pública. Son claves de curva elíptica (Curve25519) de 32 bytes, escritas en base64. `umask 077` hace que los archivos nazcan con permisos `600`, porque la clave privada no debe poder leerla nadie más. Tus claves serán otras: las de esta guía son de su laboratorio.

### Paso 3 — El túnel de ana

En el router, el túnel es una **interfaz de red** más, como `lan` o `dmz`. Se llamará `vpn` y tendrá su propia red, la 10.10.9.0/24:

```console
$ podman exec -it rl-router sh
router:/# ip link add vpn type wireguard
router:/# wg set vpn listen-port 51820 private-key /etc/wireguard/router.key
router:/# ip addr add 10.10.9.1/24 dev vpn && ip link set vpn up
router:/# wg show vpn
interface: vpn
  public key: 532HgfsMz7SLsA6MLZfm9vch1QBWIwaY28u++uuUKgg=
  private key: (hidden)
  listening port: 51820
router:/# exit
$ podman exec -it rl-web sh
web:/# ip link add vpn type wireguard
web:/# wg set vpn private-key /etc/wireguard/ana.key
web:/# ip addr add 10.10.9.2/24 dev vpn && ip link set vpn up
web:/# exit
```

El router escucha en el UDP 51820, el puerto habitual de WireGuard. `web` no fija puerto: es el cliente y siempre empieza ella. Ahora cada lado tiene que conocer al otro. Eso se hace añadiendo un **par** (*peer*): su clave pública, qué direcciones pueden venir de él (`allowed-ips`) y, si se sabe, dónde encontrarlo (`endpoint`). Las claves se pasan desde el anfitrión, para no copiarlas a mano:

```console
$ podman exec rl-router wg set vpn peer "$(podman exec rl-web cat /etc/wireguard/ana.pub)" allowed-ips 10.10.9.2/32
$ podman exec rl-web wg set vpn peer "$(podman exec rl-router cat /etc/wireguard/router.pub)" endpoint 198.51.100.2:51820 allowed-ips 10.10.0.0/16
$ podman exec rl-web ping -c2 10.10.9.1
PING 10.10.9.1 (10.10.9.1) 56(84) bytes of data.
64 bytes from 10.10.9.1: icmp_seq=1 ttl=64 time=1.02 ms
64 bytes from 10.10.9.1: icmp_seq=2 ttl=64 time=0.139 ms

--- 10.10.9.1 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1001ms
rtt min/avg/max/mdev = 0.139/0.577/1.016/0.438 ms
$ podman exec rl-web wg show vpn
interface: vpn
  public key: 1Hi9bfiLOqpA9QUWs0NHrOqkjF0AsNB9fCEyo62Kn2A=
  private key: (hidden)
  listening port: 52724

peer: 532HgfsMz7SLsA6MLZfm9vch1QBWIwaY28u++uuUKgg=
  endpoint: 198.51.100.2:51820
  allowed ips: 10.10.0.0/16
  latest handshake: 1 second ago
  transfer: 348 B received, 404 B sent
```

```anatomia
podman exec rl-router wg set vpn peer "$(podman exec rl-web cat /etc/wireguard/ana.pub)" allowed-ips 10.10.9.2/32
podman exec rl-router wg set vpn → configura la interfaz WireGuard `vpn` en el router
peer "$(podman exec rl-web cat /etc/wireguard/ana.pub)" → el par se identifica por su clave pública; el `$(…)` la lee de `rl-web`
allowed-ips 10.10.9.2/32 → las IP que se aceptan de este par y las que se le enrutan por el túnel: solo su dirección
```

El primer ping hizo el **handshake**: los dos lados se demostraron que tienen la clave privada de la pública que el otro conoce, y acordaron claves de sesión. `latest handshake` lo confirma. Fíjate en que el router no sabía dónde estaba `ana` (no le pusimos `endpoint`): lo aprende del paquete que le llega. Si mañana `ana` se conecta desde otra red, el router lo apunta y sigue funcionando.

`allowed-ips` es la idea clave de WireGuard, el *cryptokey routing*:

- **Al recibir**, un paquete descifrado con la clave de `ana` solo se acepta si su IP de origen está en sus `allowed-ips` (10.10.9.2/32). `ana` no puede hacerse pasar por otra IP de la oficina.
- **Al enviar**, el router mira a qué par corresponde la IP de destino, y con la clave de ese par cifra.

Pero `allowed-ips` **no** crea rutas:

```console
$ podman exec rl-web ping -c1 -W2 10.10.2.10
ping: connect: Network unreachable
$ podman exec rl-web ip route add 10.10.0.0/16 dev vpn
$ podman exec rl-web ping -c1 -W2 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms

```

Con la ruta, el paquete entra en el túnel, llega al router… y ahí se queda. Es el firewall del 03.

### Paso 4 — La VPN es una zona más

El firewall del router decide por pares de interfaces (`iifname . oifname`) en el mapa `zonas`, y `vpn` es una interfaz nueva que no aparece en ninguna casilla. Por eso su tráfico va a la política `drop`. ¿Qué debe poder hacer `ana` desde casa? Lo mismo que en la oficina: entrar en la DMZ como la LAN. La cadena `lan_dmz` ya existe:

```console
$ podman exec -it rl-router sh
router:/# nft add element inet filtro zonas '{ "vpn" . "dmz" : jump lan_dmz }'
router:/# exit
$ podman exec rl-web ping -c1 -W2 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.
64 bytes from 10.10.2.10: icmp_seq=1 ttl=63 time=0.699 ms

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.699/0.699/0.699/0.000 ms
$ podman exec rl-web curl -s http://10.10.2.10/
Hola desde srv
$ podman exec rl-web ssh -o BatchMode=yes ana@10.10.2.10 hostname
Host key verification failed.
```

SSH no se fía: `known_hosts` de `web` conoce a `srv` como `198.51.100.2` (por el DNAT del 06), no como `10.10.2.10`. En una terminal te preguntaría si te fías. Antes de aceptar, compara la huella con la que ya conoces:

```console
$ podman exec -it rl-web sh
web:/# ssh-keygen -lF 198.51.100.2 | grep ED25519
198.51.100.2 ED25519 SHA256:4KLU5o3hKiJpOOOoDu5/mOHZ6DiPB+yYc0x1AKXry6M
web:/# ssh-keyscan -t ed25519 10.10.2.10 2>/dev/null > /tmp/srv.pub && ssh-keygen -lf /tmp/srv.pub
256 SHA256:4KLU5o3hKiJpOOOoDu5/mOHZ6DiPB+yYc0x1AKXry6M 10.10.2.10 (ED25519)
web:/# cat /tmp/srv.pub >> /root/.ssh/known_hosts
web:/# exit
$ podman exec rl-web ssh ana@10.10.2.10 hostname
srv
$ podman exec rl-web ssh -J ana@10.10.2.10 ana@10.10.1.10 hostname
pc1
```

La misma huella: es el mismo `srv`, visto por otro camino. Con la VPN, `ana` llega a `srv` y, a través de él como bastión, a `pc1`, igual que en el 06. Al revés no hay camino:

```console
$ podman exec rl-pc1 ping -c1 -W2 10.10.9.2
PING 10.10.9.2 (10.10.9.2) 56(84) bytes of data.

--- 10.10.9.2 ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms
```

No hay casilla `lan . vpn`, y no debe haberla: un portátil que se conecta desde casa es el equipo menos controlado de la red. Lo que `ana` abre tiene vuelta (`ct state established`), pero nadie de la oficina puede iniciar una conexión hacia su portátil.

### Paso 5 — Cerrar el SSH publicado

Ya no hace falta publicar el 22. La regla de DNAT del 06 está en la tabla `ip nat`, y la forma más segura de quitarla, llegues como llegues (por la guía o con `escenario.sh`, los *handles* cambian), es volver a cargar el NAT del 04, que publica solo el 80 y el 443. El archivo empieza borrando la tabla, así que se puede cargar encima:

```console
$ podman cp exercises/04-dnat/solution/nat.nft rl-router:/etc/nat.nft
$ podman exec rl-router nft -f /etc/nat.nft
$ podman exec rl-router nft list chain ip nat prerouting
table ip nat {
	chain prerouting {
		type nat hook prerouting priority dstnat; policy accept;
		ip daddr 198.51.100.2 tcp dport { 80, 443 } dnat to 10.10.2.10
	}
}
```

Con una sola regla también valdría `nft -a list chain ip nat prerouting` y `nft replace rule … handle N` con los puertos nuevos (04); un archivo completo, en cambio, deja la tabla igual en cualquier máquina. Ahora, desde fuera:

```console
$ podman exec rl-atacante nmap -n -Pn -p 22,80,443 198.51.100.2
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-10 01:59 +0000
Nmap scan report for 198.51.100.2
Host is up (0.000024s latency).

PORT    STATE  SERVICE
22/tcp  closed ssh
80/tcp  open   http
443/tcp open   https
MAC Address: 76:05:A5:2D:FC:57 (Unknown)

Nmap done: 1 IP address (1 host up) scanned in 0.13 seconds
$ podman exec rl-atacante nmap -n -Pn -sU -p 53,51820 198.51.100.2
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-10 01:59 +0000
Nmap scan report for 198.51.100.2
Host is up (0.000027s latency).

PORT      STATE         SERVICE
53/udp    closed        domain
51820/udp open|filtered unknown
MAC Address: 76:05:A5:2D:FC:57 (Unknown)

Nmap done: 1 IP address (1 host up) scanned in 1.40 seconds
$ podman exec rl-web ssh ana@10.10.2.10 hostname
srv
```

El 22 ya no existe para internet. El 51820, que sí está abierto, sale como `open|filtered`, lo mismo que un puerto que un firewall descarta. Compáralo con el 53: un puerto UDP cerrado contesta con un ICMP «puerto inalcanzable», y WireGuard no contesta nada. Un paquete que no venga firmado con una clave conocida se tira en silencio, sin respuesta y sin gastar CPU en él. Para quien escanea, no hay nada que atacar ni que identificar.

### Paso 6 — Lo que se ve en el cable

Captura en la interfaz `wan` del router mientras `ana` hace ping a `srv`, y después en la interfaz `vpn`:

```console
$ podman exec -d rl-web sh -c 'sleep 2; ping -c2 10.10.2.10'
970882263c05c8459673b5bcccd6a6ae01fc8caac58f9882626b8d7d6ecd1d58
$ podman exec rl-router tcpdump -ni wan -c 4 udp port 51820
tcpdump: verbose output suppressed, use -v[v]... for full protocol decode
listening on wan, link-type EN10MB (Ethernet), snapshot length 262144 bytes
01:59:35.628690 IP 198.51.100.80.52724 > 198.51.100.2.51820: UDP, length 128
01:59:35.628796 IP 198.51.100.2.51820 > 198.51.100.80.52724: UDP, length 128
01:59:36.686554 IP 198.51.100.80.52724 > 198.51.100.2.51820: UDP, length 128
01:59:36.686838 IP 198.51.100.2.51820 > 198.51.100.80.52724: UDP, length 128
4 packets captured
4 packets received by filter
0 packets dropped by kernel
$ podman exec -d rl-web sh -c 'sleep 2; ping -c1 10.10.2.10'
38bebd6b0a1ef4c1025b02f6cf9a80d56b2b87d531274731e550b1216cba6f35
$ podman exec rl-router tcpdump -ni vpn -c 2
tcpdump: verbose output suppressed, use -v[v]... for full protocol decode
listening on vpn, link-type RAW (Raw IP), snapshot length 262144 bytes
01:59:39.796188 IP 10.10.9.2 > 10.10.2.10: ICMP echo request, id 17824, seq 1, length 64
01:59:39.796235 IP 10.10.2.10 > 10.10.9.2: ICMP echo reply, id 17824, seq 1, length 64
2 packets captured
2 packets received by filter
0 packets dropped by kernel
```

Es el mismo ping visto a los dos lados del túnel. En `wan`, que es lo que vería cualquiera entre la casa de `ana` y la oficina, solo hay UDP entre dos IPs públicas, todo del mismo tamaño. No se ve ICMP, ni `srv`, ni la 10.10.9.2. En `vpn`, ya descifrado, aparece el ping tal cual (`RAW`: el túnel lleva paquetes IP, sin Ethernet). Los 64 bytes del ICMP más 20 de IP suman 84. WireGuard los rellena hasta un múltiplo de 16 (96) y añade 32: 16 de cabecera (tipo, a quién va y un contador contra repeticiones) y 16 de la etiqueta que autentica. Salen los 128 de `wan`, y todos los pings pesan igual. Con la web pasa igual: el `-A` enseña el contenido como texto, y no hay ni rastro de `GET` ni de `Hola desde srv`:

```console
$ podman exec -d rl-web sh -c 'sleep 2; curl -s http://10.10.2.10/ >/dev/null'
5120cd262e6da7ec3d41775d8c31d3dd1357d93547acbc011bbbb173612cec44
$ podman exec rl-router tcpdump -ni wan -c 1 -A 'udp port 51820 and greater 200'
tcpdump: verbose output suppressed, use -v[v]... for full protocol decode
listening on wan, link-type EN10MB (Ethernet), snapshot length 262144 bytes
01:59:41.931823 IP 198.51.100.80.52724 > 198.51.100.2.51820: UDP, length 160
E...^Y..@....3dP.3d....l..Us.....I@[s........J..\V.-\.t....q...r.....>.6....y...QU.....o..<.8.;....	...G.D.dlc.<..1.A$/3U_J.[9
u`..	...a..u.Cn...0..QM.a}5C..^..,.\T..s'..oj..o....+....J]V.
1 packet captured
2 packets received by filter
0 packets dropped by kernel
```

### Paso 7 — La sede 2

La empresa abre una segunda sede con su propia LAN, 10.20.1.0/24, y su propia salida a internet. Entre las dos sedes no hay cable: solo internet (`rl-isp`). Monta la sede con un router y un equipo:

```console
$ bash scripts/red.sh rl-sede2
+ podman network create --internal --disable-dns --ipam-driver none --label lab.workshop=redes-linux rl-sede2
✔ red rl-sede2 lista
$ bash scripts/equipo.sh router2 rl-sede2:lan rl-isp:wan
+ podman run -d --name rl-router2 --hostname router2 --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-sede2:interface_name=lan --network rl-isp:interface_name=wan localhost/rl-sec:1
✔ equipo router2 listo. Entra con:  podman exec -it rl-router2 sh
$ bash scripts/equipo.sh pc4 rl-sede2
+ podman run -d --name rl-pc4 --hostname pc4 --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-sede2:interface_name=eth0 localhost/rl-sec:1
✔ equipo pc4 listo. Entra con:  podman exec -it rl-pc4 sh
$ podman exec -it rl-router2 sh
router2:/# ip addr add 10.20.1.254/24 dev lan && ip addr add 198.51.100.3/24 dev wan
router2:/# sysctl -w net.ipv4.ip_forward=1
net.ipv4.ip_forward = 1
router2:/# exit
$ podman exec -it rl-pc4 sh
pc4:/# ip addr add 10.20.1.10/24 dev eth0 && ip route add default via 10.20.1.254
pc4:/# exit
$ podman exec rl-pc1 ping -c1 -W2 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.
From 10.10.1.254 icmp_seq=1 Destination Net Unreachable

--- 10.20.1.10 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms

```

El router no sabe llegar a la 10.20.0.0/16, y no debe aprenderlo por internet: son direcciones privadas, que no se enrutan fuera. Hace falta un túnel entre los dos routers. Es lo mismo que en el paso 3, con dos diferencias: los dos extremos tienen IP fija, así que cada uno lleva el `endpoint` del otro; y cada lado deja pasar la red **entera** de la otra sede (`allowed-ips`), no una sola IP. En el router, el túnel es una interfaz nueva, `sede2`, en otro puerto (el 51820 ya lo usa `vpn`) y con **su propia clave**: si un día hay que cambiar o revocar la de un túnel, el otro no se entera. En `router2` se llama `oficina`:

```console
$ podman exec -it rl-router2 sh
router2:/# umask 077; wg genkey | tee /etc/wireguard/router2.key | wg pubkey > /etc/wireguard/router2.pub
router2:/# ip link add oficina type wireguard && wg set oficina listen-port 51820 private-key /etc/wireguard/router2.key && ip link set oficina up
router2:/# exit
$ podman exec -it rl-router sh
router:/# umask 077; wg genkey | tee /etc/wireguard/sede2.key | wg pubkey > /etc/wireguard/sede2.pub
router:/# ip link add sede2 type wireguard && wg set sede2 listen-port 51821 private-key /etc/wireguard/sede2.key && ip link set sede2 up
router:/# exit
$ podman exec rl-router wg set sede2 peer "$(podman exec rl-router2 cat /etc/wireguard/router2.pub)" endpoint 198.51.100.3:51820 allowed-ips 10.20.0.0/16
$ podman exec rl-router2 wg set oficina peer "$(podman exec rl-router cat /etc/wireguard/sede2.pub)" endpoint 198.51.100.2:51821 allowed-ips 10.10.0.0/16
$ podman exec -it rl-router sh
router:/# ip route add 10.20.0.0/16 dev sede2
router:/# exit
$ podman exec -it rl-router2 sh
router2:/# ip route add 10.10.0.0/16 dev oficina
router2:/# exit
$ podman exec rl-pc1 ping -c1 -W2 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.

--- 10.20.1.10 ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms

```

El túnel ya está, pero `sede2` es otra interfaz sin casilla en el firewall. Las dos LAN son de la misma empresa: se fían la una de la otra en los dos sentidos, y la sede 2 entra en la DMZ como la LAN:

```console
$ podman exec -it rl-router sh
router:/# nft add element inet filtro zonas '{ "lan" . "sede2" : accept, "sede2" . "lan" : accept, "sede2" . "dmz" : jump lan_dmz }'
router:/# exit
$ podman exec rl-pc1 ping -c1 -W2 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.
64 bytes from 10.20.1.10: icmp_seq=1 ttl=62 time=1.27 ms

--- 10.20.1.10 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 1.271/1.271/1.271/0.000 ms
$ podman exec rl-pc4 curl -s http://10.10.2.10/
Hola desde srv
$ podman exec rl-router wg show sede2
interface: sede2
  public key: GqLfOeVkyLjbUqk0jRl8ZaBrzGRdXWWsV5kHiFi79w4=
  private key: (hidden)
  listening port: 51821

peer: OIMibKKLZ/9qTaawf4z7PI7/XZlLYcKl/+4lhUz7BEc=
  endpoint: 198.51.100.3:51820
  allowed ips: 10.20.0.0/16
  latest handshake: 4 seconds ago
  transfer: 3.15 KiB received, 3.14 KiB sent
$ podman exec rl-pc4 traceroute -n 10.10.1.10
traceroute to 10.10.1.10 (10.10.1.10), 30 hops max, 60 byte packets
 1  10.20.1.254  0.102 ms  0.018 ms  0.015 ms
 2  * * *
 3  10.10.1.10  0.158 ms  0.144 ms  0.163 ms
```

`ttl=62`: el paquete cruzó dos routers, y entre ellos internet entera cuenta como **un solo salto**, porque viaja dentro del túnel. El `traceroute` lo confirma: `pc4`, `router2`, `router` y `pc1`. Pero `router` no contesta en el salto 2. Es el reto 2.

El mapa de zonas tiene ya las cinco interfaces del router:

```console
$ podman exec rl-router nft list map inet filtro zonas
table inet filtro {
	map zonas {
		type ifname . ifname : verdict
		elements = { "dmz" . "lan" : jump dmz_lan,
			     "sede2" . "lan" : accept,
			     "lan" . "wan" : accept,
			     "dmz" . "wan" : jump dmz_wan,
			     "lan" . "dmz" : jump lan_dmz,
			     "wan" . "dmz" : jump wan_dmz,
			     "vpn" . "dmz" : jump lan_dmz,
			     "sede2" . "dmz" : jump lan_dmz,
			     "lan" . "sede2" : accept }
	}
}
```

Las interfaces, las claves y las rutas se pierden al reiniciar, como las reglas de `nft`. En un servidor de verdad se escriben en `/etc/wireguard/vpn.conf` y se levantan con `wg-quick up vpn`, que también pone la dirección y las rutas a partir de `allowed-ips`. Las reglas de este ejercicio están en [`solution/router.nft`](solution/router.nft).

> 🛡️ **En FortiGate:** es lo mismo con otro nombre.
>
> | Aquí | En FortiGate |
> |---|---|
> | Interfaz `vpn` o `sede2` de WireGuard | Interfaz de túnel IPsec (FortiGate no trae WireGuard) |
> | Túnel `vpn` para `ana`, con su clave | VPN de acceso remoto con FortiClient (IPsec *dial-up*; SSL-VPN en versiones antiguas) |
> | Túnel `sede2` entre routers | VPN *site-to-site* IPsec, con el asistente o en *VPN › IPsec Tunnels* |
> | Casillas `vpn . dmz`, `sede2 . lan` en el mapa de zonas | Políticas de firewall con la interfaz del túnel como origen o destino |
> | `ip route add 10.20.0.0/16 dev sede2` | Ruta estática con el túnel como interfaz de salida |
>
> El 09 monta la sede 2 con IPsec, el protocolo que habla FortiGate.

## Verifica

```console
$ bash exercises/08-vpn-wireguard/check.sh
```

Comprueba el túnel de `ana` (interfaz, handshake reciente y la ruta de `web`), que entra por SSH en `srv` por la VPN y que la LAN no puede llegar a su portátil, que la IP pública ya no publica el 22 pero sí la web, y el túnel entre sedes en los dos sentidos.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ `ana` pierde el portátil. Cierra su acceso a la VPN de inmediato y comprueba que ya no entra. ¿Qué haría falta, además, si hubiera que devolverle el acceso desde un portátil nuevo?
2. ⭐⭐ En el `traceroute` del paso 7, `router` no contesta en el salto 2. Averigua por qué (pista: `allowed-ips` también filtra al recibir) y arréglalo sin tocar `router2`.
3. ⭐⭐ `ana` quiere abrir el panel con mTLS del 07 (`https://srv.oficina.lab:8443/`) desde casa, con su certificado. Haz que funcione por la VPN.
4. ⭐⭐⭐ `router2` no tiene firewall. Ponle uno en el que, desde internet, solo se vea el túnel, y en el que la sede 2 solo hable con la oficina por él.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** La lista de quién entra es la lista de pares del router. `wg set … peer CLAVE remove`.
- **2.** ¿Con qué IP de origen sale el router hacia la sede 2? `ip route get 10.20.1.10`. ¿Está en las `allowed-ips` que `router2` acepta del router?
- **3.** El router ya deja pasar el 8443 desde `vpn` (va por `lan_dmz`). ¿Y `srv`? Su firewall (02, 07) solo lo abre a la LAN. Además, `web` necesita el certificado de `ana`, la CA y el nombre del servidor.
- **4.** Dos cadenas, `input` y `forward`, con política `drop`, como en el 02 y el 03. ¿Qué tiene que entrar por `wan` para que el túnel funcione?

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `podman exec rl-router wg set vpn peer "$(podman exec rl-web cat /etc/wireguard/ana.pub)" remove`. El portátil nuevo tendrá su propio par de claves, y se añade como en el paso 3.
- **2.** Sale con `src 198.51.100.2`. `ip route replace 10.20.0.0/16 dev sede2 src 10.10.1.254`.
- **3.** En `srv`, la regla del 8443 para 10.10.9.0/24. Copia `ana.crt`, `ana.key` y `ca.crt` de `pc1` a `web`, y `curl --cacert … --cert … --key … --resolve srv.oficina.lab:8443:10.10.2.10 https://srv.oficina.lab:8443/`.
- **4.** `input`: `lo` y `lan`, `udp dport 51820` por `wan` y el ping desde `oficina`. `forward`: solo `lan ↔ oficina`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Nada que limpiar: el ejercicio 09 parte de esta red. Si la apagas o reinicias, `bash scripts/escenario.sh 08` la reconstruye (sin los retos).

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `wg genkey \| tee K \| wg pubkey > P` | Crear un par de claves de WireGuard |
| `ip link add vpn type wireguard` | Crear la interfaz del túnel |
| `wg set vpn listen-port N private-key K` | Darle a la interfaz su clave y su puerto |
| `wg set vpn peer PUB allowed-ips R [endpoint IP:P]` | Añadir un par: quién es, qué IPs trae y dónde está |
| `wg set vpn peer PUB remove` | Quitar un par (revocar un acceso) |
| `wg show vpn` | Ver los pares, el último handshake y el tráfico |
| `ip route add R dev vpn` | Mandar una red por el túnel (`allowed-ips` no crea rutas) |
| `nft add element inet filtro zonas '{ "vpn" . "dmz" : … }'` | Dar al túnel su casilla en el firewall por zonas |
| `nft -f /etc/nat.nft` (el del 04) | Volver a publicar solo el 80 y el 443, sin depender de los *handles* |
| `nmap -sU -p 51820` | Comprobar que WireGuard no contesta a desconocidos |
