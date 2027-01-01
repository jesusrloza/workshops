# 04 · Capa 3: un router entre dos redes

> **Objetivo:** unir dos redes con un router Linux. Vas a ver por qué hacen falta tres cosas para cruzar un router: que los equipos sepan a quién entregarle el paquete (ruta), que el router acepte reenviarlo (`ip_forward`) y que el destino sepa volver. Y a seguir un paquete salto a salto con `tcpdump` y `traceroute`.

![La oficina: pc1 y pc2 en la LAN, srv en la DMZ y el router con una pata en cada red](../../docs/assets/diagrams/router.svg)

Partes de la red del ejercicio 03 (`pc1` y `pc2` en `rl-lan`). Añades una segunda red, la **DMZ** (*zona desmilitarizada*: donde van los servidores), con un servidor, y un router con una interfaz en cada red.

## Antes de empezar

```console
$ bash exercises/04-router/check.sh --pre
```

Comprueba que `pc1` y `pc2` siguen como los dejó el 03 y que no existen todavía la red `rl-dmz` ni los equipos `srv` y `router`. Si apagaste los equipos o reiniciaste, la pista te dirá cómo reconstruirlos con `bash scripts/escenario.sh 03`.

## Pasos

### Paso 1 — La DMZ y su servidor

```console
$ bash scripts/red.sh rl-dmz
+ podman network create --internal --disable-dns --ipam-driver none --label lab.workshop=redes-linux rl-dmz
✔ red rl-dmz lista
$ bash scripts/equipo.sh srv rl-dmz
+ podman run -d --name rl-srv --hostname srv --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-dmz:interface_name=eth0 localhost/rl-net:1
✔ equipo srv listo. Entra con:  podman exec -it rl-srv sh
$ podman exec rl-srv ip addr add 10.10.2.10/24 dev eth0
```

Desde `pc1`, el servidor está en otra red:

```console
$ podman exec rl-pc1 ping -c1 -W1 10.10.2.10
ping: connect: Network unreachable
```

### Paso 2 — El router

Un router es un equipo con interfaces en **varias redes**. Este tendrá `lan` en `rl-lan` y `dmz` en `rl-dmz`:

```console
$ bash scripts/equipo.sh router rl-lan:lan rl-dmz:dmz
+ podman run -d --name rl-router --hostname router --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-lan:interface_name=lan --network rl-dmz:interface_name=dmz localhost/rl-net:1
✔ equipo router listo. Entra con:  podman exec -it rl-router sh
$ podman exec -it rl-router sh
router:/# ip addr add 10.10.1.254/24 dev lan
router:/# ip addr add 10.10.2.254/24 dev dmz
router:/# ip -br addr
lo               UNKNOWN        127.0.0.1/8 ::1/128
lan@if8          UP             10.10.1.254/24 fe80::6832:9cff:febe:bd9a/64
dmz@if9          UP             10.10.2.254/24 fe80::18be:daff:fe0e:4595/64
router:/# ip route
10.10.1.0/24 dev lan proto kernel scope link src 10.10.1.254
10.10.2.0/24 dev dmz proto kernel scope link src 10.10.2.254
router:/# exit
```

El router está conectado **directamente** a las dos redes. Por convenio, en este taller el router usa la `.254` de cada red (en muchas redes es la `.1`).

### Paso 3 — Dile a pc1 por dónde se sale

`pc1` solo conoce su red. Para todo lo demás necesita una **ruta por defecto**: "lo que no sea local, entrégaselo al router".

```console
$ podman exec rl-pc1 ip route add default via 10.10.1.254
$ podman exec rl-pc1 ip route
default via 10.10.1.254 dev eth0
10.10.1.0/24 dev eth0 proto kernel scope link src 10.10.1.10
$ podman exec rl-pc1 ping -c2 -W1 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.

--- 10.10.2.10 ping statistics ---
2 packets transmitted, 0 received, 100% packet loss, time 1005ms
```

Ya no es *Network unreachable* (ahora `pc1` sabe a quién dárselo), pero no hay respuesta. ¿Dónde se pierde?

### Paso 4 — Sigue el paquete: el router no reenvía

Escucha en **todas** las interfaces del router mientras repites el ping:

```console
$ podman exec -d rl-router tcpdump -U -ni any -c 2 -w /tmp/r1.pcap icmp
$ podman exec rl-pc1 ping -c2 -W1 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.

--- 10.10.2.10 ping statistics ---
2 packets transmitted, 0 received, 100% packet loss, time 1005ms
$ podman exec rl-router tcpdump -nr /tmp/r1.pcap
reading from file /tmp/r1.pcap, link-type LINUX_SLL2 (Linux cooked v2), snapshot length 262144
Warning: interface names might be incorrect
22:28:09.351267 lan   In  IP 10.10.1.10 > 10.10.2.10: ICMP echo request, id 28545, seq 1, length 64
22:28:10.380110 lan   In  IP 10.10.1.10 > 10.10.2.10: ICMP echo request, id 28545, seq 2, length 64
```

Los pings **entran** por `lan` (`In`) pero nunca **salen** por `dmz`. El motivo:

```console
$ podman exec rl-router sysctl net.ipv4.ip_forward
net.ipv4.ip_forward = 0
```

Un Linux, por defecto, **no reenvía** paquetes que no son para él: es un equipo, no un router. Con `-i any`, `tcpdump` escucha en todas las interfaces y te dice por cuál pasa cada paquete y en qué sentido (`In`/`Out`).

### Paso 5 — Conviértelo en router

```console
$ podman exec rl-router sysctl -w net.ipv4.ip_forward=1
net.ipv4.ip_forward = 1
$ podman exec rl-pc1 ping -c2 -W1 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.

--- 10.10.2.10 ping statistics ---
2 packets transmitted, 0 received, 100% packet loss, time 1057ms
```

¿Sigue sin funcionar? Escucha ahora en el **servidor**:

```console
$ podman exec -d rl-srv tcpdump -U -ni eth0 -c 2 -w /tmp/s.pcap icmp
$ podman exec rl-pc1 ping -c2 -W1 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.

--- 10.10.2.10 ping statistics ---
2 packets transmitted, 0 received, 100% packet loss, time 1012ms
$ podman exec rl-srv tcpdump -nr /tmp/s.pcap
reading from file /tmp/s.pcap, link-type EN10MB (Ethernet), snapshot length 262144
22:28:15.000703 IP 10.10.1.10 > 10.10.2.10: ICMP echo request, id 28547, seq 1, length 64
22:28:16.012131 IP 10.10.1.10 > 10.10.2.10: ICMP echo request, id 28547, seq 2, length 64
$ podman exec rl-srv ip route
10.10.2.0/24 dev eth0 proto kernel scope link src 10.10.2.10
```

Las peticiones **llegan** al servidor (el router ya reenvía), pero `srv` no sabe cómo volver a `10.10.1.10`: no es de su red y no tiene ruta por defecto. **Toda comunicación necesita camino de ida y de vuelta**, y cada equipo decide su parte solo con su propia tabla de rutas.

### Paso 6 — El camino de vuelta

```console
$ podman exec rl-srv ip route add default via 10.10.2.254
$ podman exec rl-pc1 ping -c3 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.
64 bytes from 10.10.2.10: icmp_seq=1 ttl=63 time=0.107 ms
64 bytes from 10.10.2.10: icmp_seq=2 ttl=63 time=0.071 ms
64 bytes from 10.10.2.10: icmp_seq=3 ttl=63 time=0.104 ms

--- 10.10.2.10 ping statistics ---
3 packets transmitted, 3 received, 0% packet loss, time 2026ms
rtt min/avg/max/mdev = 0.071/0.094/0.107/0.016 ms
```

Fíjate en el **`ttl=63`**. En el 03, entre `pc1` y `pc2`, era 64. El TTL (*time to live*) empieza en 64 en Linux, y **cada router que atraviesa el paquete le resta 1** (si llega a 0, el router lo descarta: así un paquete no da vueltas para siempre si hay un bucle de rutas). 63 = un router por medio.

### Paso 7 — `traceroute`: los saltos, uno a uno

```console
$ podman exec rl-pc1 traceroute -n 10.10.2.10
traceroute to 10.10.2.10 (10.10.2.10), 30 hops max, 60 byte packets
 1  10.10.1.254  0.081 ms  0.021 ms  0.017 ms
 2  10.10.2.10  0.047 ms  0.023 ms  0.021 ms
```

`traceroute` aprovecha el TTL: envía paquetes con TTL 1, 2, 3…; el router que lo deja a 0 contesta con un ICMP "*time exceeded*" y así revela su dirección. Primer salto, el router; segundo, el destino. Con `-n` no intenta traducir las IPs a nombres (aún no hay DNS).

### Paso 8 — Una ruta concreta en lugar de la de por defecto

A `pc2` no le pongas ruta por defecto: solo una ruta **hacia la DMZ**.

```console
$ podman exec rl-pc2 ip route add 10.10.2.0/24 via 10.10.1.254
$ podman exec rl-pc2 ip route
10.10.1.0/24 dev eth0 proto kernel scope link src 10.10.1.20
10.10.2.0/24 via 10.10.1.254 dev eth0
$ podman exec rl-pc2 ip route get 10.10.2.10
10.10.2.10 via 10.10.1.254 dev eth0 src 10.10.1.20 uid 0
    cache
$ podman exec rl-pc2 ip route get 8.8.8.8
RTNETLINK answers: Network unreachable
```

`pc2` llega a la DMZ, pero a nada más. Cuando hay varias rutas que encajan con un destino, **gana la más concreta** (el prefijo más largo): una ruta `/24` gana a `default` (que es `0.0.0.0/0`). Así se construyen las redes de verdad: una ruta por defecto hacia internet y rutas concretas hacia las redes internas.

```console
$ bash scripts/topologia.sh
EQUIPO     INTERFAZ   ESTADO IPv4
pc1        eth0       UP     10.10.1.10/24
           ↳ ruta por defecto → 10.10.1.254
pc2        eth0       UP     10.10.1.20/24
router     lan        UP     10.10.1.254/24
           dmz        UP     10.10.2.254/24
           ↳ reenvía (ip_forward=1)
srv        eth0       UP     10.10.2.10/24
           ↳ ruta por defecto → 10.10.2.254

RED        EQUIPOS
rl-dmz     router srv
rl-lan     pc1 pc2 router
```

## Verifica

```console
$ bash exercises/04-router/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ ¿Qué TTL ve `srv` en los pings que le llegan de `pc1`? Captúralo con `tcpdump -v`.
2. ⭐⭐ Desde `pc1`, haz un ping que llegue al router con TTL justo para morir en él. ¿Qué te contesta y quién?
3. ⭐⭐ Apaga el reenvío del router y comprueba, con `ip -s link`, que los contadores de paquetes recibidos en `lan` suben pero los enviados por `dmz` no.
4. ⭐⭐⭐ Monta un **bucle de rutas**: crea una red `rl-x` y un segundo router `router2` (`rl-lan` y `rl-x`) y haz que cada router mande `10.99.0.0/24` al otro. Haz ping a `10.99.0.1` desde `pc1` y captura qué pasa con el TTL.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `tcpdump -v` muestra la cabecera IP completa, incluido el `ttl`.
- **2.** `ping -t N` fija el TTL de salida.
- **3.** `ip -s link show dev lan` (estadísticas). Compara antes y después de unos pings.
- **4.** Necesitas `ip_forward=1` en los dos routers y una ruta `10.99.0.0/24 via …` en cada uno, apuntando al otro. Captura con `tcpdump -v icmp` en uno de ellos.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `ttl 63`: el router lo restó antes de reenviarlo. Lo que muestra `ping` en `pc1` (`ttl=63`) es el TTL de la **respuesta**, que también cruzó un router.
- **2.** `podman exec rl-pc1 ping -c1 -t1 10.10.2.10` → `From 10.10.1.254 icmp_seq=1 Time to live exceeded`.
- **3.** `podman exec rl-router ip -s link show dev lan` y `… dev dmz`, antes y después de `sysctl -w net.ipv4.ip_forward=0` y un ping (vuelve a ponerlo a 1 al terminar).
- **4.** Verás el mismo ping rebotando entre los dos routers con el TTL bajando de uno en uno hasta 0. En `pc1`, en lugar del *Time to live exceeded* que esperarías, aparece un *Redirect Host*: la solución explica qué es y cómo quitarlo.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Esto cierra el bloque 1. Borra todo (también lo del ejercicio 03):

```console
$ bash scripts/cleanup.sh -y
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `ip route add default via GW` | Ruta por defecto |
| `ip route add RED/PREF via GW` | Ruta hacia una red concreta |
| `sysctl net.ipv4.ip_forward` / `sysctl -w …=1` | Ver / activar el reenvío (convertir un Linux en router) |
| `tcpdump -ni any …` | Capturar en todas las interfaces (muestra `In`/`Out`) |
| `traceroute -n IP` | Los saltos hasta un destino |
| `ping -t N` | Ping con un TTL concreto |
| `ip -s link` | Contadores de paquetes y errores por interfaz |
