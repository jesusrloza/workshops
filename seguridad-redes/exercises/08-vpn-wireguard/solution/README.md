# Soluciones · 08

**1.**
```console
$ podman exec rl-router wg set vpn peer "$(podman exec rl-web cat /etc/wireguard/ana.pub)" remove
$ podman exec rl-router wg show vpn
interface: vpn
  public key: 532HgfsMz7SLsA6MLZfm9vch1QBWIwaY28u++uuUKgg=
  private key: (hidden)
  listening port: 51820
$ podman exec rl-web ping -c1 -W2 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms

```
Al quitar el par, el router olvida también las claves de sesión: las conexiones que `ana` tuviera abiertas se cortan en ese momento, no al caducar. En un servidor real hay que quitarla también de `/etc/wireguard/vpn.conf`, o volvería con el siguiente reinicio.

Para el portátil nuevo **no** se reutiliza la clave vieja (quien tenga el portátil perdido la tiene): se genera un par nuevo en el equipo nuevo y se añade su pública como en el paso 3. Para devolverle el acceso en el laboratorio, vuelve a añadir el par:

```console
$ podman exec rl-router wg set vpn peer "$(podman exec rl-web cat /etc/wireguard/ana.pub)" allowed-ips 10.10.9.2/32
$ podman exec rl-web ping -c1 -W2 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms

```
Tarda unos segundos: `web` sigue usando la sesión que el router ya olvidó, y cuando ve que no le contesta (unos 15 s) repite el handshake. El router, que no tiene `endpoint` para `ana`, la encuentra en ese momento.

**2.**
```console
$ podman exec rl-router ip route get 10.20.1.10
10.20.1.10 dev sede2 src 198.51.100.2 uid 0 
    cache 
```
`sede2` no tiene dirección, así que el router elige otra suya como origen, la de `wan`. Cuando `router2` descifra el paquete del salto 2 (el ICMP «tiempo agotado»), mira su origen: `198.51.100.2` no está en las `allowed-ips` del router (10.10.0.0/16), y lo descarta. Es el *cryptokey routing* haciendo su trabajo. Basta con que el router use una IP de la oficina para lo que manda por el túnel:

```console
$ podman exec rl-router ip route replace 10.20.0.0/16 dev sede2 src 10.10.1.254
$ podman exec rl-pc4 traceroute -n 10.10.1.10
traceroute to 10.10.1.10 (10.10.1.10), 30 hops max, 60 byte packets
 1  10.20.1.254  0.073 ms  0.016 ms  0.013 ms
 2  10.10.1.254  0.679 ms  0.634 ms  0.587 ms
 3  10.10.1.10  0.553 ms  0.493 ms  0.459 ms
```
La otra solución es darle a cada lado del túnel una dirección propia dentro de lo que el otro acepta. Es lo que hace `vpn` con la 10.10.9.0/24.

**3.**
```console
$ podman exec rl-pc1 cat /root/ana.crt | podman exec -i rl-web sh -c 'cat > /root/ana.crt'
$ podman exec rl-pc1 cat /root/ana.key | podman exec -i rl-web sh -c 'umask 077; cat > /root/ana.key'
$ podman exec rl-pc1 cat /root/ca.crt | podman exec -i rl-web sh -c 'cat > /root/ca.crt'
$ podman exec rl-web curl -sS --max-time 3 --cacert /root/ca.crt --cert /root/ana.crt --key /root/ana.key --resolve srv.oficina.lab:8443:10.10.2.10 https://srv.oficina.lab:8443/
curl: (28) Connection timed out after 3002 milliseconds
$ podman exec rl-srv nft -a list chain inet filtro entrada | grep 8443
		ip saddr 10.10.1.0/24 tcp dport 8443 accept # handle 11
$ podman exec rl-srv nft insert rule inet filtro entrada position 11 ip saddr 10.10.9.0/24 tcp dport 8443 accept
$ podman exec rl-web curl -sS --max-time 3 --cacert /root/ca.crt --cert /root/ana.crt --key /root/ana.key --resolve srv.oficina.lab:8443:10.10.2.10 https://srv.oficina.lab:8443/
Panel de administración de srv
```
El router ya lo dejaba pasar (`vpn . dmz` salta a `lan_dmz`, que incluye el 8443); quien lo cortaba era el firewall de `srv`, que solo abría el panel a la LAN. Es la defensa en profundidad del 02: cada capa decide por su cuenta. `--resolve` hace falta porque el certificado de `srv` vale para `srv.oficina.lab`, y `web` no usa el DNS de la oficina (el reto 3 del 07). Lo normal en una VPN es que entregue también el DNS interno, como hace `wg-quick` con la línea `DNS =`.

Fíjate en las dos capas: la VPN dice que este paquete viene del portátil de `ana`; el certificado, que quien lo usa es `ana`. Si le roban el portátil, hay que revocar las dos cosas (el reto 1 y, en la PKI, el certificado).

**4.** [`router2.nft`](router2.nft):

```console
$ podman exec rl-atacante nmap -n -Pn -p 22,53,80 198.51.100.3
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-10 02:00 +0000
Nmap scan report for 198.51.100.3
Host is up (0.000036s latency).

PORT   STATE  SERVICE
22/tcp closed ssh
53/tcp closed domain
80/tcp closed http
MAC Address: AA:E3:C8:D4:26:2F (Unknown)

Nmap done: 1 IP address (1 host up) scanned in 0.11 seconds
$ podman cp exercises/08-vpn-wireguard/solution/router2.nft rl-router2:/etc/router2.nft
$ podman exec rl-router2 nft -f /etc/router2.nft
$ podman exec rl-atacante nmap -n -Pn -p 22,53,80 198.51.100.3
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-10 02:00 +0000
Nmap scan report for 198.51.100.3
Host is up (0.000028s latency).

PORT   STATE    SERVICE
22/tcp filtered ssh
53/tcp filtered domain
80/tcp filtered http
MAC Address: AA:E3:C8:D4:26:2F (Unknown)

Nmap done: 1 IP address (1 host up) scanned in 1.30 seconds
$ podman exec rl-pc1 ping -c1 -W2 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.
64 bytes from 10.20.1.10: icmp_seq=1 ttl=62 time=0.454 ms

--- 10.20.1.10 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.454/0.454/0.454/0.000 ms
$ podman exec rl-pc4 curl -s http://10.10.2.10/
Hola desde srv
$ podman exec rl-pc4 ping -c1 -W2 198.51.100.80
PING 198.51.100.80 (198.51.100.80) 56(84) bytes of data.

--- 198.51.100.80 ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms
```
Antes, `router2` contestaba `closed` a todo: decía «aquí hay un equipo» a quien preguntara. Ahora todo sale `filtered`, salvo el 51820, que tampoco contesta. Entre sedes todo sigue funcionando, y `pc4` ya no sale a internet: la sede 2 solo habla con la oficina, por el túnel. Si se quisiera salida propia (como en el reto 15 de Redes Linux), haría falta `lan . wan` en `forward` y un `masquerade` hacia `wan`. La alternativa es mandar también internet por el túnel (`allowed-ips 0.0.0.0/0`), para que la sede 2 salga a internet por el firewall de la central.
