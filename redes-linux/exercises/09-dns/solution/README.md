# Soluciones · 09

**1.**
```console
$ podman exec rl-srv sh -c 'echo host-record=impresora.oficina.lab,10.10.1.50 >> /etc/oficina.conf'
$ podman exec rl-srv pkill dnsmasq
$ podman exec rl-srv dnsmasq --conf-file=/etc/oficina.conf
$ podman exec rl-pc1 dig +short impresora.oficina.lab
10.10.1.50
$ podman exec rl-pc1 dig +short -x 10.10.1.50
impresora.oficina.lab.
```
Sin `@`, `dig` pregunta al servidor de `/etc/resolv.conf`: el resolvedor del router, que reenvía a `srv` los nombres de `oficina.lab` y también la búsqueda inversa de la `10.10.1.0/24`. Es justo el caso de la reserva del reto 2 del ejercicio 08: una IP fija por DHCP y un nombre en el DNS, y la impresora queda localizable para todos.

**2.**
```console
$ podman exec rl-pc3 ping -c1 -W1 srv
ping: srv: Try again
$ podman exec rl-router sh -c 'echo domain=oficina.lab >> /etc/dhcp.conf'
$ podman exec rl-router sh -c 'kill $(cat /run/dnsmasq.pid)'
$ podman exec rl-router dnsmasq --conf-file=/etc/dhcp.conf
$ podman exec rl-pc3 udhcpc -i eth0 -f -q -n
udhcpc: started, v1.37.0
udhcpc: broadcasting discover
udhcpc: broadcasting select for 10.10.1.138, server 10.10.1.254
udhcpc: lease of 10.10.1.138 obtained from 10.10.1.254, lease time 3600
$ podman exec rl-pc3 cat /etc/resolv.conf
search oficina.lab
nameserver 10.10.1.254
$ podman exec rl-pc3 ping -c1 srv
PING srv.oficina.lab (10.10.2.10) 56(84) bytes of data.
64 bytes from srv.oficina.lab (10.10.2.10): icmp_seq=1 ttl=63 time=0.062 ms

--- srv.oficina.lab ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.062/0.062/0.062/0.000 ms
```
La línea `search oficina.lab` le dice al equipo: "si te dan un nombre corto, prueba a añadirle `.oficina.lab`". El DHCP la envía como opción 15 (*domain name*). El dnsmasq del DHCP usa el archivo de PID por defecto, `/run/dnsmasq.pid`: por eso lo paras con `kill` y no con `pkill`, que pararía también el resolvedor. (La IP de `pc3` puede cambiar: el préstamo es por cliente, y depende de lo que hicieras en los retos del 08.)

**3.**
```console
$ podman exec -d rl-router tcpdump -U -ni wan -c 4 -w /tmp/dns.pcap udp port 53
$ podman exec rl-pc3 getent hosts www.ejemplo.org
198.51.100.80     www.ejemplo.org  www.ejemplo.org
$ podman exec rl-router tcpdump -nr /tmp/dns.pcap
reading from file /tmp/dns.pcap, link-type EN10MB (Ethernet), snapshot length 262144
00:53:21.341615 IP 198.51.100.2.41416 > 198.51.100.80.53: 47300+ [1au] AAAA? www.ejemplo.org. (44)
00:53:21.341772 IP 198.51.100.80.53 > 198.51.100.2.41416: 47300 0/0/1 (44)
00:53:21.342104 IP 198.51.100.2.43438 > 198.51.100.80.53: 12230+ [1au] A? www.ejemplo.org. (44)
00:53:21.342205 IP 198.51.100.80.53 > 198.51.100.2.43438: 12230* 1/0/1 A 198.51.100.80 (60)
```
Las consultas salen en claro: cualquiera en el camino (tu operador, la wifi de un hotel) ve cada nombre que resuelves, aunque luego la web vaya por HTTPS. `getent` pidió la dirección IPv6 (`AAAA?`, sin respuesta: `0/0/1`) y la IPv4 (`A?`). Salen desde la IP del router: el resolvedor pregunta en nombre de toda la oficina, y desde fuera no se sabe qué PC lo pidió. Para cifrar el DNS existen DNS sobre TLS (DoT, puerto 853) y DNS sobre HTTPS (DoH).

**4.**
```console
$ podman exec rl-pc1 dig +noall +answer ejemplo.org
ejemplo.org.		3557	IN	A	198.51.100.80
$ podman exec rl-web pkill dnsmasq
$ podman exec rl-web dnsmasq --interface=eth0 --bind-interfaces --no-resolv --no-hosts --local=/ejemplo.org/ --host-record=ejemplo.org,198.51.100.81 --host-record=www.ejemplo.org,198.51.100.80 --local-ttl=3600
$ podman exec rl-pc1 dig +noall +answer @198.51.100.80 ejemplo.org
ejemplo.org.		3600	IN	A	198.51.100.81
$ podman exec rl-pc1 dig +noall +answer ejemplo.org
ejemplo.org.		3556	IN	A	198.51.100.80
$ podman exec rl-router sh -c 'kill -HUP $(cat /run/dnsmasq-dns.pid)'
$ podman exec rl-pc1 dig +noall +answer ejemplo.org
ejemplo.org.		3600	IN	A	198.51.100.81
$ podman exec rl-web pkill dnsmasq
$ podman exec rl-web dnsmasq --interface=eth0 --bind-interfaces --no-resolv --no-hosts --local=/ejemplo.org/ --host-record=ejemplo.org,198.51.100.80 --host-record=www.ejemplo.org,198.51.100.80 --local-ttl=3600
$ podman exec rl-router sh -c 'kill -HUP $(cat /run/dnsmasq-dns.pid)'
```
El autoritativo ya da la IP nueva, pero el resolvedor sigue dando la vieja de su caché durante casi una hora más. Es lo que pasa en internet cuando alguien cambia de servidor una web: durante un rato, unos usuarios llegan al nuevo y otros al viejo, según la caché de su resolvedor. Por eso, antes de una migración, se baja el TTL del registro unos días antes. Tú puedes vaciar tu caché, pero no la de los demás.

El mismo efecto juega a favor de un atacante que consiga meter una respuesta falsa en la caché de un resolvedor (*DNS cache poisoning*): durará todo su TTL, y la verán todos los que usen ese resolvedor.
