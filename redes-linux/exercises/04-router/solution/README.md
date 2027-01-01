# Soluciones · 04

**1.**
```console
$ podman exec -d rl-srv tcpdump -U -vni eth0 -c 2 -w /tmp/t.pcap icmp
$ podman exec rl-pc1 ping -c1 10.10.2.10
$ podman exec rl-srv tcpdump -vnr /tmp/t.pcap
reading from file /tmp/t.pcap, link-type EN10MB (Ethernet), snapshot length 262144
00:18:55.953793 IP (tos 0x0, ttl 63, id 50998, offset 0, flags [DF], proto ICMP (1), length 84)
    10.10.1.10 > 10.10.2.10: ICMP echo request, id 26208, seq 1, length 64
00:18:55.953809 IP (tos 0x0, ttl 64, id 54055, offset 0, flags [none], proto ICMP (1), length 84)
    10.10.2.10 > 10.10.1.10: ICMP echo reply, id 26208, seq 1, length 64
```
La petición llega con `ttl 63`: salió de `pc1` con 64 y el router le restó 1. La respuesta **sale** de `srv` con `ttl 64` y llegará a `pc1` con 63, que es lo que muestra `ping`.

**2.**
```console
$ podman exec rl-pc1 ping -c1 -t1 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.
From 10.10.1.254 icmp_seq=1 Time to live exceeded

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms
```
Con TTL 1, el router lo deja en 0, lo descarta y avisa a `pc1` con un ICMP *Time to live exceeded* firmado con **su** IP en esa red (`10.10.1.254`). Es exactamente lo que hace `traceroute` en su primer salto. El ping cuenta el aviso como error (`+1 errors`), no como respuesta.

**3.**
```console
$ podman exec rl-router sysctl -w net.ipv4.ip_forward=0
net.ipv4.ip_forward = 0
$ podman exec rl-router ip -s link show dev lan
3: lan@if9: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 65520 qdisc noqueue state UP mode DEFAULT group default qlen 1000
    link/ether ea:aa:6a:59:f6:e1 brd ff:ff:ff:ff:ff:ff link-netnsid 0
    RX:  bytes packets errors dropped  missed   mcast
          1642      19      0       0       0       0
    TX:  bytes packets errors dropped carrier collsns
           516       6      0       0       0       0
$ podman exec rl-router ip -s link show dev dmz
2: dmz@if8: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 65520 qdisc noqueue state UP mode DEFAULT group default qlen 1000
    link/ether 72:0c:b9:f5:06:82 brd ff:ff:ff:ff:ff:ff link-netnsid 0
    RX:  bytes packets errors dropped  missed   mcast
          1692      20      0       0       0       0
    TX:  bytes packets errors dropped carrier collsns
           516       6      0       0       0       0
$ podman exec rl-pc1 ping -c10 -i0.2 -W1 10.10.2.10
…
10 packets transmitted, 0 received, 100% packet loss, time 1864ms
$ podman exec rl-router ip -s link show dev lan
3: lan@if9: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 65520 qdisc noqueue state UP mode DEFAULT group default qlen 1000
    link/ether ea:aa:6a:59:f6:e1 brd ff:ff:ff:ff:ff:ff link-netnsid 0
    RX:  bytes packets errors dropped  missed   mcast
          2804      32      0       0       0       0
    TX:  bytes packets errors dropped carrier collsns
           628       8      0       0       0       0
$ podman exec rl-router ip -s link show dev dmz
2: dmz@if8: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 65520 qdisc noqueue state UP mode DEFAULT group default qlen 1000
    link/ether 72:0c:b9:f5:06:82 brd ff:ff:ff:ff:ff:ff link-netnsid 0
    RX:  bytes packets errors dropped  missed   mcast
          1692      20      0       0       0       0
    TX:  bytes packets errors dropped carrier collsns
           586       7      0       0       0       0
$ podman exec rl-router sysctl -w net.ipv4.ip_forward=1
net.ipv4.ip_forward = 1
```
`RX packets` de `lan` sube de 19 a 32 (los 10 pings más algo de ARP), pero `TX packets` de `dmz` apenas se mueve (de 6 a 7: tráfico de fondo de IPv6, no tus pings). Los paquetes entran y mueren dentro del router. Usa un número de pings que destaque sobre el ruido, como aquí 10.

Ojo: esos paquetes no cuentan como `dropped`. Esa columna es para los que la tarjeta no pudo entregar al sistema. Un paquete que el sistema decide no reenviar se descarta más arriba y no aparece en `ip -s link`.

**4.**

Un segundo router con una pata en la LAN (`10.10.1.253`) y otra en una red nueva:

```console
$ bash scripts/red.sh rl-x
$ bash scripts/equipo.sh router2 rl-lan:lan rl-x:x
$ podman exec rl-router2 ip addr add 10.10.1.253/24 dev lan
$ podman exec rl-router2 ip addr add 10.10.9.254/24 dev x
$ podman exec rl-router2 sysctl -w net.ipv4.ip_forward=1
net.ipv4.ip_forward = 1
$ podman exec rl-router ip route add 10.99.0.0/24 via 10.10.1.253
$ podman exec rl-router2 ip route add 10.99.0.0/24 via 10.10.1.254
```

Cada router cree que el otro sabe llegar a `10.99.0.0/24`. Captura en el router mientras haces un ping:

```console
$ podman exec -d rl-router tcpdump -U -vni lan -c 7 -w /tmp/bucle.pcap icmp
$ podman exec rl-pc1 ping -c1 -W2 10.99.0.1
PING 10.99.0.1 (10.99.0.1) 56(84) bytes of data.
From 10.10.1.254 icmp_seq=1 Redirect Host(New nexthop: 10.10.1.253)

--- 10.99.0.1 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms
$ podman exec rl-router tcpdump -vnr /tmp/bucle.pcap
reading from file /tmp/bucle.pcap, link-type EN10MB (Ethernet), snapshot length 262144
00:19:25.156477 IP (tos 0x0, ttl 64, id 55635, offset 0, flags [DF], proto ICMP (1), length 84)
    10.10.1.10 > 10.99.0.1: ICMP echo request, id 26213, seq 1, length 64
00:19:25.156504 IP (tos 0xc0, ttl 64, id 45890, offset 0, flags [none], proto ICMP (1), length 112)
    10.10.1.254 > 10.10.1.10: ICMP redirect 10.99.0.1 to host 10.10.1.253, length 92
	IP (tos 0x0, ttl 63, id 55635, offset 0, flags [DF], proto ICMP (1), length 84)
    10.10.1.10 > 10.99.0.1: ICMP echo request, id 26213, seq 1, length 64
00:19:25.156576 IP (tos 0x0, ttl 63, id 55635, offset 0, flags [DF], proto ICMP (1), length 84)
    10.10.1.10 > 10.99.0.1: ICMP echo request, id 26213, seq 1, length 64
00:19:25.156598 IP (tos 0x0, ttl 62, id 55635, offset 0, flags [DF], proto ICMP (1), length 84)
    10.10.1.10 > 10.99.0.1: ICMP echo request, id 26213, seq 1, length 64
00:19:25.156600 IP (tos 0x0, ttl 61, id 55635, offset 0, flags [DF], proto ICMP (1), length 84)
    10.10.1.10 > 10.99.0.1: ICMP echo request, id 26213, seq 1, length 64
…
00:19:25.156714 IP (tos 0x0, ttl 2, id 55635, offset 0, flags [DF], proto ICMP (1), length 84)
    10.10.1.10 > 10.99.0.1: ICMP echo request, id 26213, seq 1, length 64
00:19:25.156716 IP (tos 0x0, ttl 1, id 55635, offset 0, flags [DF], proto ICMP (1), length 84)
    10.10.1.10 > 10.99.0.1: ICMP echo request, id 26213, seq 1, length 64
```

El **mismo** paquete (fíjate en `id 55635`) pasa 64 veces por la LAN, con el TTL bajando de uno en uno: el router lo manda a `router2`, `router2` lo devuelve al router… En menos de un milisegundo llega a 0 y el que lo tiene lo descarta. Sin TTL, ese paquete seguiría dando vueltas para siempre, y cada nuevo ping añadiría otro.

**¿Y el *Redirect*?** Cuando un router reenvía un paquete por la **misma** interfaz por la que le llegó, avisa al emisor con un ICMP *redirect*: "para ese destino, no pases por mí; dáselo directamente a `10.10.1.253`". `pc1` lo acepta y lo apunta en su caché de rutas:

```console
$ podman exec rl-pc1 ip route get 10.99.0.1
10.99.0.1 via 10.10.1.254 dev eth0 src 10.10.1.10 uid 0
    cache <redirected> expires 298sec
```

Aquí los dos routers se redirigen mutuamente y `pc1` acaba otra vez en `10.10.1.254`. Además, esos avisos gastan el cupo de mensajes ICMP que el kernel permite hacia `pc1` (como mucho uno por segundo por destino), y por eso el *Time to live exceeded* no llega. Desactívalos en los dos routers y repite:

```console
$ podman exec rl-router sysctl -w net.ipv4.conf.all.send_redirects=0 net.ipv4.conf.lan.send_redirects=0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.lan.send_redirects = 0
$ podman exec rl-router2 sysctl -w net.ipv4.conf.all.send_redirects=0 net.ipv4.conf.lan.send_redirects=0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.lan.send_redirects = 0
$ podman exec rl-pc1 ip route flush cache
$ podman exec rl-pc1 ping -c1 -W2 10.99.0.1
PING 10.99.0.1 (10.99.0.1) 56(84) bytes of data.
From 10.10.1.253 icmp_seq=1 Time to live exceeded

--- 10.99.0.1 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms
$ podman exec rl-pc1 traceroute -n -m 6 10.99.0.1
traceroute to 10.99.0.1 (10.99.0.1), 6 hops max, 60 byte packets
 1  10.10.1.254  0.696 ms  0.590 ms  0.552 ms
 2  10.10.1.253  0.522 ms  0.477 ms  0.444 ms
 3  10.10.1.254  0.413 ms  0.393 ms  0.358 ms
 4  10.10.1.253  0.326 ms  0.293 ms  0.257 ms
 5  * * *
 6  * * *
```

Un `traceroute` con IPs que se repiten alternándose es la firma de un bucle de rutas. Los `* * *` del final no indican que el bucle se acabe: es el mismo límite de mensajes ICMP por segundo.

> 🛡️ **En seguridad:** que un equipo acepte *redirects* permite a cualquiera de su red desviar su tráfico con un solo paquete falso. Las guías de bastionado (CIS, por ejemplo) piden `send_redirects=0` en los equipos que no son routers y `accept_redirects=0` en todos.

Borra lo del reto:

```console
$ podman rm -f rl-router2
$ podman network rm rl-x
$ podman exec rl-router ip route del 10.99.0.0/24
```
