# Soluciones · 05

**1.** `-s 1372`. La MTU más pequeña del camino es la de la DMZ, 1400, y de ahí se restan 20 bytes de cabecera IP y 8 de cabecera ICMP: 1400 − 28 = 1372. Es el último ping del paso 5.

**2.**
```console
$ podman exec rl-pc1 ip route flush cache
$ podman exec -d rl-srv tcpdump -U -vni eth0 -c 8 -w /tmp/frag.pcap icmp
$ podman exec rl-pc1 ping -c1 -s 3000 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 3000(3028) bytes of data.
3008 bytes from 10.10.2.10: icmp_seq=1 ttl=63 time=0.314 ms

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.314/0.314/0.314/0.000 ms
$ podman exec rl-srv tcpdump -vnr /tmp/frag.pcap
reading from file /tmp/frag.pcap, link-type EN10MB (Ethernet), snapshot length 262144
00:34:58.697964 IP (tos 0x0, ttl 63, id 5364, offset 0, flags [+], proto ICMP (1), length 1396)
    10.10.1.10 > 10.10.2.10: ICMP echo request, id 55427, seq 1, length 1376
00:34:58.697995 IP (tos 0x0, ttl 63, id 5364, offset 1376, flags [+], proto ICMP (1), length 124)
    10.10.1.10 > 10.10.2.10: ip-proto-1
00:34:58.698095 IP (tos 0x0, ttl 63, id 5364, offset 1480, flags [+], proto ICMP (1), length 1396)
    10.10.1.10 > 10.10.2.10: ip-proto-1
00:34:58.698097 IP (tos 0x0, ttl 63, id 5364, offset 2856, flags [+], proto ICMP (1), length 124)
    10.10.1.10 > 10.10.2.10: ip-proto-1
00:34:58.698121 IP (tos 0x0, ttl 63, id 5364, offset 2960, flags [none], proto ICMP (1), length 68)
    10.10.1.10 > 10.10.2.10: ip-proto-1
00:34:58.698152 IP (tos 0x0, ttl 64, id 8707, offset 0, flags [+], proto ICMP (1), length 1396)
    10.10.2.10 > 10.10.1.10: ICMP echo reply, id 55427, seq 1, length 1376
00:34:58.698156 IP (tos 0x0, ttl 64, id 8707, offset 1376, flags [+], proto ICMP (1), length 1396)
    10.10.2.10 > 10.10.1.10: ip-proto-1
00:34:58.698159 IP (tos 0x0, ttl 64, id 8707, offset 2752, flags [none], proto ICMP (1), length 276)
    10.10.2.10 > 10.10.1.10: ip-proto-1
```
Sin DF, los paquetes grandes se **fragmentan**: se parten en trozos que comparten el mismo `id` (5364) y llevan su posición en `offset`. `flags [+]` significa "vienen más trozos"; el último lleva `[none]`. Solo el primero tiene la cabecera ICMP, por eso los demás salen como `ip-proto-1`.

Llegan **cinco** trozos, partidos dos veces. `pc1` partió los 3008 bytes en trozos para su MTU de 1500 (offsets 0, 1480 y 2960). Después, el router partió cada trozo de 1500 en dos para que cupiera en la DMZ: 1396 + 124. La respuesta de `srv` solo se parte una vez, porque sale ya a 1400.

Fragmentar funciona, pero cuesta: si se pierde un trozo, se pierde el paquete entero, y muchos firewalls descartan fragmentos. Por eso TCP usa PMTUD y no fragmenta.

**3.**
```console
$ podman exec rl-router sysctl -w net.ipv4.icmp_echo_ignore_all=1
net.ipv4.icmp_echo_ignore_all = 1
$ podman exec rl-pc1 ping -c1 -W1 10.10.1.254
PING 10.10.1.254 (10.10.1.254) 56(84) bytes of data.

--- 10.10.1.254 ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms
$ podman exec rl-pc1 traceroute -n 10.10.2.10
traceroute to 10.10.2.10 (10.10.2.10), 30 hops max, 60 byte packets
 1  10.10.1.254  0.312 ms  0.262 ms  0.246 ms
 2  10.10.2.10  0.232 ms  0.197 ms  0.180 ms
$ podman exec rl-router sysctl -w net.ipv4.icmp_echo_ignore_all=0
net.ipv4.icmp_echo_ignore_all = 0
```
El router ya no contesta al ping, pero sigue en `traceroute`: `traceroute` envía paquetes UDP con TTL bajo y el router responde con *time exceeded*, que no es un *echo*. No responder al ping no esconde un equipo; solo lo hace un poco menos visible.

**4.**
```console
$ podman exec rl-router nft add table ip filtro
$ podman exec rl-router nft add chain ip filtro entrada '{ type filter hook input priority 0; }'
$ podman exec rl-router nft add rule ip filtro entrada icmp type echo-request drop
$ podman exec rl-pc1 ping -c1 -W1 10.10.1.254
PING 10.10.1.254 (10.10.1.254) 56(84) bytes of data.

--- 10.10.1.254 ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms
$ podman exec rl-pc1 ping -c1 -M do -s 1472 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 1472(1500) bytes of data.
From 10.10.1.254 icmp_seq=1 Frag needed and DF set (mtu = 1400)

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms
$ podman exec rl-pc1 traceroute -n 10.10.2.10
traceroute to 10.10.2.10 (10.10.2.10), 30 hops max, 60 byte packets
 1  10.10.1.254  0.093 ms  0.019 ms  0.016 ms
 2  10.10.2.10  0.043 ms * *
$ podman exec rl-pc1 ping -c1 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.
64 bytes from 10.10.2.10: icmp_seq=1 ttl=63 time=0.092 ms

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.092/0.092/0.092/0.000 ms
$ podman exec rl-router nft delete table ip filtro
```
La cadena `input` solo ve lo que va **dirigido al router**: el ping a `srv` lo atraviesa (eso es `forward`) y sigue funcionando. Los mensajes que el router genera (*Frag needed*, *time exceeded*) salen por `output`, donde no hay ninguna regla. Las `* *` del último salto son el límite de un mensaje ICMP por segundo de `srv`, no el firewall.

Esta es la política sensata para ICMP: decidir tipo a tipo, no todo o nada.
