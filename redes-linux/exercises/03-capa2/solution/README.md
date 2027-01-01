# Soluciones · 03

**1.**
```console
$ podman exec rl-pc1 ping -b -c2 -W1 10.10.1.255
WARNING: pinging broadcast address
PING 10.10.1.255 (10.10.1.255) 56(84) bytes of data.

--- 10.10.1.255 ping statistics ---
2 packets transmitted, 0 received, 100% packet loss, time 1012ms
$ podman exec rl-pc2 sysctl net.ipv4.icmp_echo_ignore_broadcasts
net.ipv4.icmp_echo_ignore_broadcasts = 1
```
El ping llega a todos (es un broadcast), pero Linux no contesta a pings dirigidos a un broadcast. Es una protección contra el ataque *smurf*: con una sola petición falsificada, cientos de equipos respondían a la víctima.

**2.**
```console
$ podman exec rl-pc2 ip addr add 10.10.1.21/24 dev eth0
$ podman exec rl-pc1 ping -c1 10.10.1.21
64 bytes from 10.10.1.21: icmp_seq=1 ttl=64 time=0.100 ms
$ podman exec rl-pc1 ip neigh
10.10.1.21 dev eth0 lladdr 0e:c0:13:58:68:38 REACHABLE
10.10.1.20 dev eth0 lladdr 0e:c0:13:58:68:38 STALE
$ podman exec rl-pc2 ip addr del 10.10.1.21/24 dev eth0
```
Dos IPs, la misma MAC: es la misma tarjeta. (Quita la segunda al terminar.)

**3.**
```console
$ podman exec rl-pc2 tshark -r /tmp/arp.pcap -V
…
Ethernet II, Src: 26:7a:17:dc:2d:f0 (26:7a:17:dc:2d:f0), Dst: Broadcast (ff:ff:ff:ff:ff:ff)
…
Address Resolution Protocol (request)
    Hardware type: Ethernet (1)
    Protocol type: IPv4 (0x0800)
    Opcode: request (1)
    Sender MAC address: 26:7a:17:dc:2d:f0 (26:7a:17:dc:2d:f0)
    Sender IP address: 10.10.1.10
    Target MAC address: 00:00:00_00:00:00 (00:00:00:00:00:00)
    Target IP address: 10.10.1.20
```
`tshark` es Wireshark en la terminal: disecciona cada capa. En la pregunta, la MAC de destino va a ceros: es justo lo que no se sabe.

**4.**
```console
$ bash scripts/equipo.sh pc4 rl-lan
$ podman exec rl-pc4 arping -D -I eth0 -c2 10.10.1.20
ARPING 10.10.1.20 from 0.0.0.0 eth0
Unicast reply from 10.10.1.20 [0E:C0:13:58:68:38]  0.578ms
Sent 1 probes (1 broadcast(s))
Received 1 response(s)
$ podman rm -f rl-pc4
```
Si alguien contesta, la IP está ocupada (y `arping` sale con código 1). Si se la pusieras de todos modos, los demás equipos irían cambiando en su tabla de vecinos la MAC de `10.10.1.20` según quién hubiera hablado el último: conexiones que se cortan "al azar". Los clientes DHCP hacen esta comprobación antes de usar una dirección.
