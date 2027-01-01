# 11 · IPv6: la oficina en doble pila

> **Objetivo:** darle IPv6 a la oficina sin quitarle IPv4. Verás que cada equipo ya tenía una dirección IPv6 sin que hicieras nada, cómo se encuentran los vecinos sin ARP, cómo el router anuncia la red para que los equipos se configuren solos (SLAAC), y por qué un anuncio falso es tan peligroso como un servidor DHCP falso.

![IPv6 en la oficina: el router anuncia el prefijo de cada red (RA) y cada equipo construye su dirección con el prefijo y su MAC](../../docs/assets/diagrams/ipv6.svg)

IPv4 tiene unos 4300 millones de direcciones, y hace años que no quedan libres. Por eso existe NAT (ejercicio 07). IPv6 usa direcciones de 128 bits: hay tantas que cada red local recibe un bloque de 2⁶⁴ direcciones, y NAT deja de hacer falta. Hoy casi todas las redes funcionan en **doble pila**: IPv4 e IPv6 a la vez, cada una con sus direcciones y sus rutas.

## Antes de empezar

El bloque 3 empieza con la oficina sencilla: `pc1` y `pc2` en la LAN, `srv` en la DMZ y el router entre las dos, con las MTU del ejercicio 05. Si vienes del 10, ya borraste todo; reconstrúyela:

```console
$ bash scripts/escenario.sh 05
$ bash exercises/11-ipv6/check.sh --pre
```

## Pasos

### Paso 1 — IPv6 ya estaba aquí

```console
$ podman exec rl-pc1 ip -6 addr show dev eth0
2: eth0@if160: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc noqueue state UP group default qlen 1000 link-netnsid 0
    inet6 fe80::6c60:edff:fef3:4ebf/64 scope link proto kernel_ll
       valid_lft forever preferred_lft forever
```

Nunca le pusiste una IPv6 a `pc1`, pero tiene una. Es la dirección de **enlace local** (*link-local*): todas empiezan por `fe80::`, y Linux se la da sola a cada interfaz en cuanto se levanta. Solo sirve dentro de su red (`scope link`), y los routers no la reenvían nunca. Con ella los equipos se hablan desde el primer segundo, sin servidor y sin configurar nada.

Cómo se lee una dirección IPv6:

- Son 8 grupos de 4 cifras hexadecimales separados por `:`, y se pueden abreviar: se quitan los ceros a la izquierda de cada grupo, y una sola vez se puede cambiar una serie de grupos a cero por `::`. `fe80::6c60:edff:fef3:4ebf` es `fe80:0000:0000:0000:6c60:edff:fef3:4ebf`.
- `/64` es el prefijo, como en IPv4: los primeros 64 bits son la red, y los otros 64, el equipo. En IPv6 las redes locales son siempre `/64`.

¿De dónde salen los últimos 64 bits? De la MAC:

```console
$ podman exec rl-pc1 ip link show eth0
2: eth0@if160: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc noqueue state UP mode DEFAULT group default qlen 1000
    link/ether 6e:60:ed:f3:4e:bf brd ff:ff:ff:ff:ff:ff link-netnsid 0
```

| | |
|---|---|
| MAC | `6e:60:ed` · `f3:4e:bf` |
| Se parte por la mitad y se mete `ff:fe` en medio | `6e:60:ed:ff:fe:f3:4e:bf` |
| Se invierte el séptimo bit del primer byte (`6e` = `0110 1110` → `0110 1100` = `6c`) | `6c:60:ed:ff:fe:f3:4e:bf` |
| Se agrupa de dos en dos bytes | `6c60:edff:fef3:4ebf` |

Este método se llama **EUI-64**. La `fffe` en medio de una dirección te dice que se fabricó con una MAC.

Los tipos de dirección que verás en este ejercicio:

| Prefijo | Tipo | Equivale en IPv4 a |
|---|---|---|
| `::1` | Loopback, el propio equipo | `127.0.0.1` |
| `fe80::/10` | Enlace local: solo dentro de la red | `169.254.0.0/16`, pero siempre presente |
| `2001:db8::/32` | Reservado para documentación y laboratorios | `198.51.100.0/24` |
| `fd00::/8` | Direcciones privadas (ULA) | `10.0.0.0/8` |
| `2000::/3` | Direcciones globales, públicas en internet | Las IPs públicas |
| `ff00::/8` | Multicast | `224.0.0.0/4`. En IPv6 no hay broadcast: lo sustituye el multicast |

### Paso 2 — Vecinos sin ARP

IPv6 no usa ARP. Para averiguar la MAC de un vecino usa **ND** (*Neighbor Discovery*), unos mensajes de ICMPv6. Captura en `pc1` mientras hace ping a `ff02::1`, la dirección multicast de **todos los equipos de la red**:

```console
$ podman exec -d rl-pc1 tcpdump -U -ni eth0 -c 14 -w /tmp/nd.pcap icmp6
$ podman exec rl-pc1 ping -c2 ff02::1%eth0
PING ff02::1%eth0 (ff02::1%eth0) 56 data bytes
64 bytes from fe80::6c60:edff:fef3:4ebf%eth0: icmp_seq=1 ttl=64 time=0.288 ms
64 bytes from fe80::64f5:8bff:fe39:a40e%eth0: icmp_seq=1 ttl=64 time=0.335 ms
64 bytes from fe80::b0cf:c5ff:fe8a:a988%eth0: icmp_seq=1 ttl=64 time=0.361 ms
64 bytes from fe80::4c52:efff:fe56:b3b5%eth0: icmp_seq=1 ttl=64 time=0.479 ms
64 bytes from fe80::6c60:edff:fef3:4ebf%eth0: icmp_seq=2 ttl=64 time=0.084 ms

--- ff02::1%eth0 ping statistics ---
2 packets transmitted, 2 received, +3 duplicates, 0% packet loss, time 1038ms
rtt min/avg/max/mdev = 0.084/0.309/0.479/0.129 ms
```

```anatomia
ping -c2 ff02::1%eth0
-c2                          → dos pings
ff02::1                      → multicast «todos los equipos de este enlace»
%eth0                        → por qué interfaz: una dirección fe80:: o ff02:: existe en todas las redes a la vez, así que hay que decir en cuál
```

Contesta todo el enlace: `pc1` a sí mismo (`6c60:…`), `pc2` (`4c52:…`), el router (`b0cf:…`) y uno más, `64f5:…`. Ese es el **switch**: el bridge que Podman crea en Linux para `rl-lan` no tiene IPv4, pero Linux le da una dirección de enlace local, como a cualquier interfaz. Los switches gestionables de verdad también tienen una. `ping` espera una respuesta por envío y cuenta las demás como `duplicates`; en la segunda ronda ni siquiera las enseña, pero llegaron: míralas en la captura.

```console
$ podman exec rl-pc1 tshark -r /tmp/nd.pcap
    1   0.000000 fe80::6c60:edff:fef3:4ebf → ff02::1      ICMPv6 118 Echo (ping) request id=0xa26e, seq=1, hop limit=1
    2   0.000110 fe80::64f5:8bff:fe39:a40e → ff02::1:fff3:4ebf ICMPv6 86 Neighbor Solicitation for fe80::6c60:edff:fef3:4ebf from 66:f5:8b:39:a4:0e
    3   0.000133 fe80::6c60:edff:fef3:4ebf → fe80::64f5:8bff:fe39:a40e ICMPv6 86 Neighbor Advertisement fe80::6c60:edff:fef3:4ebf (sol, ovr) is at 6e:60:ed:f3:4e:bf
    4   0.000158 fe80::b0cf:c5ff:fe8a:a988 → ff02::1:fff3:4ebf ICMPv6 86 Neighbor Solicitation for fe80::6c60:edff:fef3:4ebf from b2:cf:c5:8a:a9:88
    5   0.000166 fe80::6c60:edff:fef3:4ebf → fe80::b0cf:c5ff:fe8a:a988 ICMPv6 86 Neighbor Advertisement fe80::6c60:edff:fef3:4ebf (sol, ovr) is at 6e:60:ed:f3:4e:bf
    6   0.000168 fe80::4c52:efff:fe56:b3b5 → ff02::1:fff3:4ebf ICMPv6 86 Neighbor Solicitation for fe80::6c60:edff:fef3:4ebf from 4e:52:ef:56:b3:b5
    7   0.000175 fe80::6c60:edff:fef3:4ebf → fe80::4c52:efff:fe56:b3b5 ICMPv6 86 Neighbor Advertisement fe80::6c60:edff:fef3:4ebf (sol, ovr) is at 6e:60:ed:f3:4e:bf
    8   0.000176 fe80::64f5:8bff:fe39:a40e → fe80::6c60:edff:fef3:4ebf ICMPv6 118 Echo (ping) reply id=0xa26e, seq=1, hop limit=64
    9   0.000197 fe80::b0cf:c5ff:fe8a:a988 → fe80::6c60:edff:fef3:4ebf ICMPv6 118 Echo (ping) reply id=0xa26e, seq=1, hop limit=64
   10   0.000199 fe80::4c52:efff:fe56:b3b5 → fe80::6c60:edff:fef3:4ebf ICMPv6 118 Echo (ping) reply id=0xa26e, seq=1, hop limit=64
   11   1.038425 fe80::6c60:edff:fef3:4ebf → ff02::1      ICMPv6 118 Echo (ping) request id=0xa26e, seq=2, hop limit=1
   12   1.038473 fe80::64f5:8bff:fe39:a40e → fe80::6c60:edff:fef3:4ebf ICMPv6 118 Echo (ping) reply id=0xa26e, seq=2, hop limit=64
   13   1.038507 fe80::b0cf:c5ff:fe8a:a988 → fe80::6c60:edff:fef3:4ebf ICMPv6 118 Echo (ping) reply id=0xa26e, seq=2, hop limit=64
   14   1.038509 fe80::4c52:efff:fe56:b3b5 → fe80::6c60:edff:fef3:4ebf ICMPv6 118 Echo (ping) reply id=0xa26e, seq=2, hop limit=64
```

Antes de contestar, cada vecino necesita la MAC de `pc1`. Es el mismo problema que resolvía ARP en el ejercicio 03, con otros nombres:

| ARP (IPv4) | ND (IPv6) |
|---|---|
| *ARP request*: «¿quién tiene la 10.10.1.10?», por **broadcast**, a todos | *Neighbor Solicitation* (paquetes 2, 4 y 6): «¿quién tiene `fe80::6c60:…`?», por **multicast** |
| *ARP reply*: «la tiene esta MAC» | *Neighbor Advertisement* (3, 5 y 7): «`is at 6e:60:ed:f3:4e:bf`» |
| `ip neigh` | `ip -6 neigh` |

Fíjate en el destino de las preguntas: `ff02::1:fff3:4ebf`. No van a todos, sino a la dirección multicast **de nodo solicitado**: `ff02::1:ff` seguido de los últimos 24 bits de la dirección buscada (`f3:4ebf`). Solo escuchan en ella los equipos cuyas direcciones acaban así: casi siempre, solo el buscado. ARP molesta a todos los equipos de la red; ND, a casi ninguno.

La tabla de vecinos de `pc1` se ha llenado:

```console
$ podman exec rl-pc1 ip -6 neigh
fe80::64f5:8bff:fe39:a40e dev eth0 lladdr 66:f5:8b:39:a4:0e DELAY
fe80::4c52:efff:fe56:b3b5 dev eth0 lladdr 4e:52:ef:56:b3:b5 DELAY
fe80::b0cf:c5ff:fe8a:a988 dev eth0 lladdr b2:cf:c5:8a:a9:88 DELAY
```

### Paso 3 — El router en doble pila

Las direcciones de enlace local no salen de su red. Para que `pc1` llegue a `srv` por IPv6, cada red necesita un prefijo global y el router tiene que reenviar IPv6. La oficina usará prefijos de documentación que recuerdan a los de IPv4:

| Red | IPv4 | IPv6 | Router |
|---|---|---|---|
| LAN | `10.10.1.0/24` | `2001:db8:10:1::/64` | `2001:db8:10:1::1` |
| DMZ | `10.10.2.0/24` | `2001:db8:10:2::/64` | `2001:db8:10:2::1` |

En IPv6 es costumbre poner el router en la `::1` de cada red.

```console
$ podman exec rl-router ip addr add 2001:db8:10:1::1/64 dev lan
$ podman exec rl-router ip addr add 2001:db8:10:2::1/64 dev dmz
$ podman exec rl-router sysctl -w net.ipv6.conf.all.forwarding=1
net.ipv6.conf.all.forwarding = 1
```

Es lo mismo que hiciste en el ejercicio 04 con IPv4, y es independiente: `ip_forward` reenvía solo IPv4, y `ipv6.conf.all.forwarding`, solo IPv6.

### Paso 4 — El router se anuncia: SLAAC

En IPv4, los equipos se configuraban solos con DHCP (ejercicio 08). En IPv6 basta con que el router **se anuncie**: envía de vez en cuando un *Router Advertisement* (RA) que dice «soy un router, y esta red es `2001:db8:10:1::/64`». Cada equipo pega a ese prefijo sus 64 bits EUI-64 y ya tiene dirección global. Esto se llama **SLAAC** (*Stateless Address Autoconfiguration*): no hay servidor que reparta ni recuerde nada.

Antes, un detalle del laboratorio:

```console
$ podman exec rl-pc1 cat /proc/sys/net/ipv6/conf/eth0/autoconf
0
$ podman exec rl-pc1 sysctl -w net.ipv6.conf.eth0.autoconf=1
net.ipv6.conf.eth0.autoconf = 1
```

`autoconf` decide si el equipo construye direcciones con los prefijos que anuncia el router. Podman lo apaga en sus contenedores; en un Linux normal viene a `1`. Lo enciendes en `pc1` y lo dejas apagado en `pc2`, para comparar.

Los anuncios los envía `dnsmasq`, el del ejercicio 08, con la configuración de [`ra.conf`](ra.conf):

```ini
port=0
enable-ra
interface=lan
interface=dmz
dhcp-range=::,constructor:lan,ra-only,64,30m
dhcp-range=::,constructor:dmz,ra-only,64,30m
```

`port=0` apaga el DNS, y `enable-ra` enciende los anuncios. Cada `dhcp-range` dice qué anunciar: `constructor:lan` toma el prefijo de la dirección que tiene puesta la interfaz `lan` (por eso hiciste antes el paso 3), `ra-only` anuncia solo para SLAAC, sin DHCPv6, y `30m` es el tiempo de vida del prefijo. Captura en `pc1` mientras arrancas `dnsmasq`:

```console
$ podman cp exercises/11-ipv6/ra.conf rl-router:/etc/ra.conf
$ podman exec -d rl-pc1 tcpdump -U -ni eth0 -c 1 -w /tmp/ra.pcap 'icmp6 and ip6[40] == 134'
$ podman exec rl-router dnsmasq --conf-file=/etc/ra.conf
$ sleep 5
$ podman exec rl-pc1 tshark -r /tmp/ra.pcap -c1 -V -O icmpv6 | grep -E 'Type|Flag|Prefix|lifetime|Source link|MTU'
    Type: Router Advertisement (134)
    Flags: 0x00, Prf (Default Router Preference): Medium
    Router lifetime (s): 1800
    ICMPv6 Option (Prefix information : 2001:db8:10:1::/64)
        Type: Prefix information (3)
        Prefix Length: 64
        Flag: 0xc0, On-link flag(L), Autonomous address-configuration flag(A)
        Prefix: 2001:db8:10:1::
    ICMPv6 Option (MTU : 1500)
        Type: MTU (5)
        MTU: 1500
    ICMPv6 Option (Source link-layer address : b2:cf:c5:8a:a9:88)
        Type: Source link-layer address (1)
```

```anatomia
tcpdump -U -ni eth0 -c 1 -w /tmp/ra.pcap 'icmp6 and ip6[40] == 134'
-c 1                         → para en cuanto llega el primer anuncio
icmp6                        → solo ICMPv6
ip6[40] == 134               → y, de él, el byte 40 del paquete (el primero tras la cabecera IPv6 de 40 bytes, el tipo de ICMPv6) igual a 134: Router Advertisement
```

Un solo anuncio lleva todo lo que `pc1` necesita:

| Campo | Qué le dice a `pc1` |
|---|---|
| `Router lifetime: 1800` | «Úsame como ruta por defecto durante 30 minutos». El origen del anuncio (la `fe80::` del router) será la puerta de enlace |
| `Prefix information: 2001:db8:10:1::/64` | La red. La bandera `L` dice que está aquí mismo, sin router por medio; la `A`, que puedes construirte una dirección con ella |
| `MTU: 1500` | La MTU de esta red, para que todos usen la misma |
| `Source link-layer address` | La MAC del router: así no hace falta preguntarla con ND |

El resultado en `pc1`:

```console
$ podman exec rl-pc1 ip -6 addr show dev eth0
2: eth0@if160: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc noqueue state UP group default qlen 1000 link-netnsid 0
    inet6 2001:db8:10:1:6c60:edff:fef3:4ebf/64 scope global dynamic mngtmpaddr proto kernel_ra
       valid_lft 1794sec preferred_lft 1794sec
    inet6 fe80::6c60:edff:fef3:4ebf/64 scope link proto kernel_ll
       valid_lft forever preferred_lft forever
$ podman exec rl-pc1 ip -6 route
2001:db8:10:1::/64 dev eth0 proto kernel metric 256 expires 1793sec pref medium
fe80::/64 dev eth0 proto kernel metric 256 pref medium
default via fe80::b0cf:c5ff:fe8a:a988 dev eth0 proto ra metric 1024 expires 1793sec hoplimit 64 pref medium
```

- La dirección global es el prefijo anunciado más la misma parte EUI-64 de la link-local: `2001:db8:10:1:` + `6c60:edff:fef3:4ebf`. `proto kernel_ra` dice que la creó el kernel a partir de un RA, y `dynamic`, que caduca (`valid_lft`) si el router deja de anunciarse.
- La ruta por defecto va a la dirección **de enlace local** del router, no a `2001:db8:10:1::1`. En IPv6 es lo normal: la link-local del router no cambia aunque cambie el prefijo de la red.

Compara con `pc2`, que tiene `autoconf` apagado:

```console
$ podman exec rl-pc2 ip -6 -br addr
lo               UNKNOWN        ::1/128
eth0@if161       UP             fe80::4c52:efff:fe56:b3b5/64
$ podman exec rl-pc2 ip -6 route show default
default via fe80::b0cf:c5ff:fe8a:a988 dev eth0 proto ra metric 1024 expires 1793sec hoplimit 64 pref medium
```

`pc2` no construyó ninguna dirección, pero **sí aceptó la ruta por defecto**. Son dos ajustes distintos: `autoconf` decide si se crean direcciones con el prefijo, y `accept_ra`, si se hace caso al anuncio. Ese segundo ajusta las rutas, y está encendido. Lo recordarás en el reto 4.

> 💡 **¿Y el DNS?** Un RA puede anunciar también servidores DNS (opción RDNSS), y existe DHCPv6 para las redes que quieren llevar la cuenta de qué equipo tiene qué dirección. Aquí no hace falta ninguno de los dos.

### Paso 5 — Doble pila de punta a punta

`srv` es un servidor: le conviene una dirección fija, que no dependa de su MAC. Se la pones a mano, y arrancas la web del ejercicio 06:

```console
$ podman exec rl-srv ip addr add 2001:db8:10:2::10/64 dev eth0
$ podman exec rl-srv sh -c 'mkdir -p /www && echo "Hola desde srv" > /www/index.html && httpd -p 80 -h /www'
$ podman exec rl-pc1 ping -c2 2001:db8:10:2::10
PING 2001:db8:10:2::10 (2001:db8:10:2::10) 56 data bytes
64 bytes from 2001:db8:10:2::10: icmp_seq=1 ttl=63 time=2079 ms
64 bytes from 2001:db8:10:2::10: icmp_seq=2 ttl=63 time=1024 ms

--- 2001:db8:10:2::10 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1055ms
rtt min/avg/max/mdev = 1024.043/1551.358/2078.673/527.315 ms, pipe 2
```

Funciona, aunque `srv` no tiene ruta puesta a mano: la sacó del RA del router en la DMZ, igual que `pc2`. Las primeras respuestas tardan uno o dos segundos. Una dirección IPv6 nueva pasa un momento como **provisional** (*tentative*): antes de usarla, el equipo pregunta con ND si alguien más la tiene. Es la **detección de direcciones duplicadas** (DAD), y la verás fallar en el reto 3. Mientras tanto, el router guarda los pings de `pc1`. Si repites el ping, los tiempos son normales.

```console
$ podman exec rl-pc1 traceroute -n 2001:db8:10:2::10
traceroute to 2001:db8:10:2::10 (2001:db8:10:2::10), 30 hops max, 80 byte packets
 1  2001:db8:10:1::1  0.093 ms  0.023 ms  0.018 ms
 2  2001:db8:10:2::10  0.042 ms  0.023 ms  0.020 ms
```

El mismo camino que en IPv4: el router y `srv`. Y la misma web, por las dos pilas:

```console
$ podman exec rl-pc1 curl -s http://10.10.2.10/
Hola desde srv
$ podman exec rl-pc1 curl -s 'http://[2001:db8:10:2::10]/'
Hola desde srv
$ podman exec rl-srv ss -tln
State  Recv-Q Send-Q Local Address:Port Peer Address:Port
LISTEN 0      9                  *:80              *:*
```

En una URL, la dirección IPv6 va entre corchetes: sin ellos, `curl` no sabría dónde acaban los `:` de la dirección y empieza el del puerto. `ss` muestra `*:80`: `httpd` escucha en todas las direcciones de las dos pilas a la vez.

> 🛡️ **En seguridad:** IPv6 viene encendido en casi todos los sistemas, aunque nadie lo haya configurado. Una red «solo IPv4» suele tener, en realidad, todos sus equipos hablando IPv6 por enlace local, y aceptando anuncios de cualquiera. Un firewall que solo filtra IPv4 deja pasar todo el tráfico IPv6. Un equipo que envía RA falsos se convierte en la puerta de enlace de toda la red (reto 4). La defensa: **RA Guard** en los switches, que solo deja pasar anuncios por el puerto del router; `accept_ra=0` en los servidores con configuración fija; y reglas de firewall para las dos pilas.

## Verifica

Deja la oficina en doble pila: el router con sus dos direcciones IPv6 y anunciándolas, `pc1` con su dirección SLAAC y `srv` con la `::10`:

```console
$ bash exercises/11-ipv6/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Calcula a mano la dirección SLAAC que tendría `pc2` a partir de su MAC. Comprueba tu cálculo encendiendo `autoconf` en `pc2`.
2. ⭐⭐ `ff02::1` es «todos los equipos». Busca la dirección multicast de «todos los routers» y haz ping desde `pc1`. ¿Quién contesta?
3. ⭐⭐ Pon a `pc2` a mano la misma dirección global que tiene `pc1`. ¿Qué pasa? ¿Puede usarla? Después, quítasela.
4. ⭐⭐⭐ Convierte `pc2` en un **router falso**: que anuncie el prefijo `2001:db8:bad::/64` con preferencia alta. ¿Qué direcciones y rutas por defecto tiene ahora `pc1`? ¿Por dónde saldría su tráfico hacia internet? Después, deja `pc1` como estaba.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `ip link show eth0` en `pc2`, y la tabla del paso 1. Para comprobarlo, el `sysctl` del paso 4, y haz que el router se anuncie otra vez: al arrancar, `dnsmasq` envía varios anuncios seguidos.
- **2.** Las direcciones multicast «bien conocidas» de IPv6 empiezan por `ff02::`. Busca en la documentación (o en internet) cuál es la de *all routers*.
- **3.** `ip addr add` y después `ip -6 addr show dev eth0`: mira las palabras que aparecen tras `scope global`.
- **4.** `dnsmasq` puede anunciar desde `pc2`, igual que desde el router: necesita que `pc2` tenga una dirección del prefijo falso. `dnsmasq --help` y busca `ra-param` para la preferencia.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** Partes la MAC por la mitad, metes `ff:fe`, inviertes el bit `02` del primer byte y le pegas delante `2001:db8:10:1:`. Para comprobarlo: `podman exec rl-pc2 sysctl -w net.ipv6.conf.eth0.autoconf=1`, reinicia `dnsmasq` en el router (`pkill dnsmasq` y otra vez el comando del paso 4), espera unos segundos y `ip -6 addr`. Después vuelve a ponerlo a `0` y `ip -6 addr flush dev eth0 scope global`.
- **2.** `ff02::2`. Contesta solo el router: `pc2` y el switch no reenvían IPv6.
- **3.** La dirección queda marcada `dadfailed tentative`: el DAD vio que ya la tenía `pc1`, y `pc2` nunca la usará. Quítala con `ip addr del … dev eth0`.
- **4.** En `pc2`: `ip addr add 2001:db8:bad::20/64 dev eth0`, un par de segundos de espera (el DAD de la dirección nueva) y `dnsmasq --port=0 --enable-ra --interface=eth0 --dhcp-range=::,constructor:eth0,ra-only,64 --ra-param=eth0,high,10`. `pc1` acaba con dos direcciones globales y dos rutas por defecto, y gana la de `pref high`: la de `pc2`. Para deshacerlo: `pkill dnsmasq` y `ip addr del` en `pc2`, y en `pc1` `ip -6 addr del` la dirección `2001:db8:bad:…` e `ip -6 route del default via` la link-local de `pc2`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

El ejercicio 12 monta su propia red dentro de una caja y no usa la oficina. Si no vas a hacer los retos, bórralo todo:

```console
$ bash scripts/cleanup.sh -y
```

`bash scripts/escenario.sh 11` reconstruye la oficina tal como queda al final de este ejercicio.

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `ip -6 addr` · `ip -6 route` · `ip -6 neigh` | Direcciones, rutas y vecinos IPv6 |
| `ping ff02::1%eth0` | Ping a todos los equipos del enlace (la `%` dice por qué interfaz) |
| `sysctl -w net.ipv6.conf.all.forwarding=1` | Que un router reenvíe IPv6 |
| `sysctl -w net.ipv6.conf.eth0.autoconf=1` | Que un equipo construya su dirección con los prefijos anunciados (SLAAC) |
| `dnsmasq --conf-file=ra.conf` (`enable-ra`, `ra-only`) | Enviar anuncios de router |
| `tcpdump … 'icmp6 and ip6[40] == 134'` | Capturar solo los anuncios de router |
| `curl 'http://[2001:db8::10]/'` | Una dirección IPv6 en una URL, entre corchetes |
