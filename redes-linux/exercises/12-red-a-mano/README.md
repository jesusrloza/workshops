# 12 · La red a mano: namespaces, cables, switches y VLANs

> **Objetivo:** construir una red sin Podman, con las piezas del kernel de Linux que Podman usa por debajo: namespaces de red (los equipos), pares veth (los cables) y un bridge (el switch). Después dividirás el switch en VLANs y las unirás con un router por un único cable *trunk*.

![La caja: cinco namespaces (a, b, c, d y el router r) enchufados por pares veth al switch br0, dividido en la VLAN 10 y la VLAN 20; el router llega a las dos por un puerto trunk](../../docs/assets/diagrams/red-a-mano.svg)

Desde el ejercicio 00b, `scripts/red.sh` y `scripts/equipo.sh` te han dado switches y equipos hechos. Aquí los fabricas tú, pieza a pieza. Todo pasa dentro de un contenedor nuevo, **la caja**, que no usa la oficina ni ninguna red `rl-*`.

## Antes de empezar

```console
$ bash exercises/12-red-a-mano/check.sh --pre
```

## Pasos

### Paso 1 — La caja

```console
$ podman run -d --name rl-caja --hostname caja --privileged --label lab.workshop=redes-linux --network none localhost/rl-net:1
f4607be43de35ed5bd47507b85b559260247496502d11a3f19f3d1d297917ba7
$ podman cp exercises/12-red-a-mano/ns rl-caja:/usr/local/bin/ns
```

```anatomia
podman run -d --name rl-caja --hostname caja --privileged --label lab.workshop=redes-linux --network none localhost/rl-net:1
--privileged                 → todos los permisos dentro del contenedor: crear namespaces, interfaces y bridges
--label lab.workshop=redes-linux → para que cleanup.sh la borre con lo demás
--network none               → sin ninguna red de Podman: solo tendrá lo que crees tú
```

`--privileged` suena peligroso, y en un contenedor con root de verdad lo es. Aquí Podman funciona sin root (*rootless*):

```console
$ podman exec -it rl-caja sh
caja:/# cat /proc/self/uid_map
         0       1000          1
         1     100000      65536
caja:/# ip -br link
lo               UNKNOWN        00:00:00:00:00:00 <LOOPBACK,UP,LOWER_UP>
```

La primera línea dice que el usuario `0` (root) de la caja es el usuario `1000` de tu máquina: tú. La caja tiene todos los permisos, pero solo sobre lo suyo. Lo que hagas dentro no toca la red de tu máquina. Y la caja empieza vacía: solo `lo`.

### Paso 2 — Dos equipos y un cable

Un **namespace de red** es una copia aislada de la pila de red de Linux: sus propias interfaces, IPs, rutas y firewall. Es exactamente lo que tiene cada contenedor de este taller. Crea dos:

```console
caja:/# ip netns add a
caja:/# ip netns add b
caja:/# ip netns list
b
a
caja:/# ip netns exec a ip link
mount of /sys failed: Operation not permitted
```

`ip netns exec EQUIPO COMANDO` es la forma habitual de ejecutar algo dentro de un namespace. Aquí falla. Además de entrar en el namespace, intenta montar un `/sys` nuevo, y el kernel no deja hacerlo desde un contenedor sin root. Para eso copiaste el archivo [`ns`](ns) en el paso 1. Hace lo mismo, sin montar nada:

```sh
n=$1; shift
exec nsenter --net="/run/netns/$n" "$@"
```

`nsenter --net=…` ejecuta el comando dentro del namespace de red indicado. Así que `ns a ip link` es tu `ip netns exec a ip link`:

```console
caja:/# ns a ip -br link
lo               DOWN           00:00:00:00:00:00 <LOOPBACK>
```

El equipo `a` existe, pero solo tiene `lo`, y apagada. Le hace falta un cable. Un **par veth** es eso: dos interfaces unidas, y lo que entra por una sale por la otra:

```console
caja:/# ip link add veth-a type veth peer name veth-b
caja:/# ip -br link
lo               UNKNOWN        00:00:00:00:00:00 <LOOPBACK,UP,LOWER_UP>
veth-b@veth-a    DOWN           9a:7c:02:16:2c:0c <BROADCAST,MULTICAST,M-DOWN>
veth-a@veth-b    DOWN           ae:ae:64:15:25:12 <BROADCAST,MULTICAST,M-DOWN>
```

Las dos puntas están todavía en la caja: `veth-a@veth-b` se lee «`veth-a`, unida a `veth-b`». Enchufa cada punta en un equipo, enciéndelas y ponles IP:

```console
caja:/# ip link set veth-a netns a
caja:/# ip link set veth-b netns b
caja:/# ip -br link
lo               UNKNOWN        00:00:00:00:00:00 <LOOPBACK,UP,LOWER_UP>
caja:/# ns a ip link set veth-a up
caja:/# ns a ip addr add 192.168.0.1/24 dev veth-a
caja:/# ns b ip link set veth-b up
caja:/# ns b ip addr add 192.168.0.2/24 dev veth-b
caja:/# ns a ping -c2 192.168.0.2
PING 192.168.0.2 (192.168.0.2) 56(84) bytes of data.
64 bytes from 192.168.0.2: icmp_seq=1 ttl=64 time=0.128 ms
64 bytes from 192.168.0.2: icmp_seq=2 ttl=64 time=0.056 ms

--- 192.168.0.2 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1052ms
rtt min/avg/max/mdev = 0.056/0.092/0.128/0.036 ms
caja:/# ns a ip -br link
lo               DOWN           00:00:00:00:00:00 <LOOPBACK>
veth-a@if2       UP             ae:ae:64:15:25:12 <BROADCAST,MULTICAST,UP,LOWER_UP>
```

Dos equipos y un cable cruzado. Fíjate en `veth-a@if2`: la otra punta ya no está en este namespace, así que `ip` solo puede decir su número de interfaz (la 2 de `b`). Es lo que veías en los equipos de la oficina: el `eth0@if160` de `pc1` es una punta de un par veth, y la otra está enchufada al switch de Podman.

### Paso 3 — Un switch

Con un cable se unen dos equipos. Para más, hace falta un switch: en Linux, un **bridge**. Borra los dos equipos (con ellos desaparece el cable) y monta cuatro, cada uno con su cable a un puerto del switch `br0`:

```console
caja:/# ip netns del a
caja:/# ip netns del b
caja:/# ip link add br0 type bridge
caja:/# ip link set br0 up
caja:/# for e in a b c d; do ip netns add $e; ip link add p$e type veth peer name eth0 netns $e; ip link set p$e master br0 up; ns $e ip link set eth0 up; done
```

El bucle hace, para cada equipo `a`, `b`, `c` y `d`:

```anatomia
ip link add p$e type veth peer name eth0 netns $e
p$e                          → una punta del cable, en la caja: será el puerto del switch (pa, pb…)
peer name eth0               → la otra punta se llama eth0…
netns $e                     → …y va directa al equipo, como en los contenedores
```

Después, `ip link set p$e master br0 up` enchufa el puerto en el switch, y `ns $e ip link set eth0 up` enciende la tarjeta del equipo. El plan de direcciones ya prepara las dos VLAN del paso 4:

| Equipo | VLAN (paso 4) | IP |
|---|---|---|
| `a` | 10 | `10.0.10.1/24` |
| `b` | 10 | `10.0.10.2/24` |
| `c` | 20 | `10.0.20.3/24` |
| `d` | 20 | `10.0.20.4/24` |

```console
caja:/# ns a ip addr add 10.0.10.1/24 dev eth0
caja:/# ns b ip addr add 10.0.10.2/24 dev eth0
caja:/# ns c ip addr add 10.0.20.3/24 dev eth0
caja:/# ns d ip addr add 10.0.20.4/24 dev eth0
caja:/# bridge link
5: pa@if2: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 master br0 state forwarding priority 32 cost 2
6: pb@if2: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 master br0 state forwarding priority 32 cost 2
7: pc@if2: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 master br0 state forwarding priority 32 cost 2
8: pd@if2: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 master br0 state forwarding priority 32 cost 2
caja:/# ns a ping -c1 10.0.10.2
PING 10.0.10.2 (10.0.10.2) 56(84) bytes of data.
64 bytes from 10.0.10.2: icmp_seq=1 ttl=64 time=0.130 ms

--- 10.0.10.2 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.130/0.130/0.130/0.000 ms
caja:/# ns a ping -c1 10.0.20.3
ping: connect: Network unreachable
```

`bridge link` lista los cuatro puertos de `br0`, en estado `forwarding`. `a` llega a `b`, que está en su subred. A `c` no llega: `10.0.20.3` es otra subred, y `a` no tiene router (ejercicio 04).

Pero los cuatro equipos **sí comparten el switch**. Las IPv4 no lo demuestran; las direcciones de enlace local del ejercicio 11, sí, porque no dependen de ninguna subred:

```console
caja:/# ns a ping -w2 ff02::1%eth0
PING ff02::1%eth0 (ff02::1%eth0) 56 data bytes
64 bytes from fe80::98d9:9bff:fea9:2a9c%eth0: icmp_seq=1 ttl=64 time=0.257 ms
64 bytes from fe80::5c2a:11ff:feab:aeeb%eth0: icmp_seq=1 ttl=64 time=0.311 ms
64 bytes from fe80::c487:ff:fe16:33a9%eth0: icmp_seq=1 ttl=64 time=0.312 ms
64 bytes from fe80::94e4:21ff:fe87:e677%eth0: icmp_seq=1 ttl=64 time=0.312 ms
64 bytes from fe80::98d9:9bff:fea9:2a9c%eth0: icmp_seq=2 ttl=64 time=0.120 ms
64 bytes from fe80::5c2a:11ff:feab:aeeb%eth0: icmp_seq=2 ttl=64 time=0.175 ms
64 bytes from fe80::c487:ff:fe16:33a9%eth0: icmp_seq=2 ttl=64 time=0.176 ms
64 bytes from fe80::94e4:21ff:fe87:e677%eth0: icmp_seq=2 ttl=64 time=0.177 ms

--- ff02::1%eth0 ping statistics ---
2 packets transmitted, 2 received, +6 duplicates, 0% packet loss, time 1047ms
rtt min/avg/max/mdev = 0.120/0.230/0.312/0.072 ms
caja:/# ip -6 -br addr show br0
br0              UP             fe80::98d9:9bff:fea9:2a9c/64
```

```anatomia
ping -w2 ff02::1%eth0
-w2                          → durante 2 segundos, cuente las respuestas que cuente (con -c, ping pararía en la primera)
```

Contestan cuatro: `b` (`94e4:…`), `c` (`c487:…`), `d` (`5c2a:…`) y el propio switch `br0` (`98d9:…`), como el switch de Podman en el ejercicio 11. Todos ven los broadcast y multicast de todos.

### Paso 4 — VLANs: un switch que se parte en dos

`a` y `b` son de ventas; `c` y `d`, de administración. Que compartan switch significa que cualquiera de ventas ve el tráfico de difusión de administración, y puede hablarle directamente en capa 2. Una **VLAN** parte un switch en varios switches virtuales: cada puerto pertenece a una VLAN, y el switch solo pasa tramas entre puertos de la misma.

```console
caja:/# ip link set br0 type bridge vlan_filtering 1
caja:/# bridge vlan show
port              vlan-id
br0               1 PVID Egress Untagged
pa                1 PVID Egress Untagged
pb                1 PVID Egress Untagged
pc                1 PVID Egress Untagged
pd                1 PVID Egress Untagged
```

Con `vlan_filtering` activado, todos los puertos empiezan en la VLAN 1, la de serie. Cambia cada uno a la suya y sácalos de la 1:

```console
caja:/# bridge vlan add dev pa vid 10 pvid untagged
caja:/# bridge vlan add dev pb vid 10 pvid untagged
caja:/# bridge vlan add dev pc vid 20 pvid untagged
caja:/# bridge vlan add dev pd vid 20 pvid untagged
caja:/# for p in pa pb pc pd; do bridge vlan del dev $p vid 1; done
caja:/# bridge vlan show
port              vlan-id
br0               1 PVID Egress Untagged
pa                10 PVID Egress Untagged
pb                10 PVID Egress Untagged
pc                20 PVID Egress Untagged
pd                20 PVID Egress Untagged
```

```anatomia
bridge vlan add dev pa vid 10 pvid untagged
dev pa                       → el puerto del switch donde está enchufado a
vid 10                       → pertenece a la VLAN 10
pvid                         → lo que entre sin etiqueta por este puerto es de la VLAN 10
untagged                     → y lo que salga por él, sale sin etiqueta: el equipo no sabe nada de VLANs
```

Un puerto así, con una sola VLAN y sin etiquetas, es un **puerto de acceso**: el de un PC normal. Repite el ping a todos:

```console
caja:/# ns a ping -w2 ff02::1%eth0
PING ff02::1%eth0 (ff02::1%eth0) 56 data bytes
64 bytes from fe80::94e4:21ff:fe87:e677%eth0: icmp_seq=1 ttl=64 time=0.129 ms
64 bytes from fe80::94e4:21ff:fe87:e677%eth0: icmp_seq=2 ttl=64 time=0.064 ms

--- ff02::1%eth0 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1053ms
rtt min/avg/max/mdev = 0.064/0.096/0.129/0.032 ms
caja:/# ns c ping -w2 ff02::1%eth0
PING ff02::1%eth0 (ff02::1%eth0) 56 data bytes
64 bytes from fe80::5c2a:11ff:feab:aeeb%eth0: icmp_seq=1 ttl=64 time=0.198 ms
64 bytes from fe80::5c2a:11ff:feab:aeeb%eth0: icmp_seq=2 ttl=64 time=0.095 ms

--- ff02::1%eth0 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1017ms
rtt min/avg/max/mdev = 0.095/0.146/0.198/0.051 ms
```

Ahora `a` solo ve a `b`, y `c` solo ve a `d`. Ni siquiera `br0` contesta: se quedó en la VLAN 1. La tabla de direcciones MAC del switch lo confirma:

```console
caja:/# bridge fdb show br br0 | grep -v permanent
ae:1c:f2:83:49:92 dev pa vlan 10 master br0
ae:1c:f2:83:49:92 dev pa master br0
96:e4:21:87:e6:77 dev pb vlan 10 master br0
96:e4:21:87:e6:77 dev pb master br0
c6:87:00:16:33:a9 dev pc vlan 20 master br0
c6:87:00:16:33:a9 dev pc master br0
5e:2a:11:ab:ae:eb dev pd vlan 20 master br0
5e:2a:11:ab:ae:eb dev pd master br0
```

Es la tabla del ejercicio 03, visto desde dentro del switch: qué MAC hay detrás de cada puerto. Las entradas con `vlan` son las nuevas: el switch lleva ahora **una tabla por VLAN**. Las que no la tienen son de antes de activar las VLAN, y caducan solas en unos minutos.

### Paso 5 — Un router por un solo cable: el trunk

Las VLAN separan, pero ventas y administración tienen que poder hablar, con un router de por medio que decida qué pasa. Podrías darle al router un cable por VLAN. Con dos VLAN vale; con veinte, no. Lo normal es **un solo cable**, un **trunk**, que lleva varias VLAN a la vez: cada trama viaja con una **etiqueta 802.1Q** que dice de qué VLAN es.

El router `r` se enchufa en el puerto `pr`, que lleva las VLAN 10 y 20 etiquetadas:

```console
caja:/# ip netns add r
caja:/# ip link add pr type veth peer name eth0 netns r
caja:/# ip link set pr master br0 up
caja:/# bridge vlan add dev pr vid 10
caja:/# bridge vlan add dev pr vid 20
caja:/# bridge vlan del dev pr vid 1
caja:/# bridge vlan show dev pr
port              vlan-id
pr                10
                  20
```

Sin `pvid` ni `untagged`: por `pr` solo entran y salen tramas etiquetadas. Dentro de `r`, una **subinterfaz** por VLAN: `eth0.10` pone y quita la etiqueta 10, y `eth0.20`, la 20. Para el router son dos tarjetas distintas, como `lan` y `dmz` en la oficina:

```console
caja:/# ns r ip link set eth0 up
caja:/# ns r ip link add link eth0 name eth0.10 type vlan id 10
caja:/# ns r ip link add link eth0 name eth0.20 type vlan id 20
caja:/# ns r ip link set eth0.10 up
caja:/# ns r ip link set eth0.20 up
caja:/# ns r ip addr add 10.0.10.254/24 dev eth0.10
caja:/# ns r ip addr add 10.0.20.254/24 dev eth0.20
caja:/# ns r sysctl -w net.ipv4.ip_forward=1
net.ipv4.ip_forward = 1
caja:/# ns r ip -br addr
lo               DOWN
eth0@if9         UP             fe80::cc17:9cff:fe59:712d/64
eth0.10@eth0     UP             10.0.10.254/24 fe80::cc17:9cff:fe59:712d/64
eth0.20@eth0     UP             10.0.20.254/24 fe80::cc17:9cff:fe59:712d/64
```

```anatomia
ip link add link eth0 name eth0.10 type vlan id 10
link eth0                    → sobre la interfaz física eth0 (la del trunk)
name eth0.10                 → la subinterfaz nueva; «.10» es solo la costumbre de nombrarla así
type vlan id 10              → todo lo que salga por ella lleva la etiqueta 10, y recibe lo que llegue con esa etiqueta
```

Y cada equipo, su puerta de enlace:

```console
caja:/# ns a ip route add default via 10.0.10.254
caja:/# ns b ip route add default via 10.0.10.254
caja:/# ns c ip route add default via 10.0.20.254
caja:/# ns d ip route add default via 10.0.20.254
caja:/# exit
```

Sal de la caja y captura en el trunk mientras `a` hace ping a `c`:

```console
$ podman exec -d rl-caja tcpdump -U -eni pr -c 4 -w /tmp/trunk.pcap icmp
$ podman exec rl-caja ns a ping -c1 10.0.20.3
PING 10.0.20.3 (10.0.20.3) 56(84) bytes of data.
64 bytes from 10.0.20.3: icmp_seq=1 ttl=63 time=0.115 ms

--- 10.0.20.3 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.115/0.115/0.115/0.000 ms
$ podman exec rl-caja tcpdump -enr /tmp/trunk.pcap
reading from file /tmp/trunk.pcap, link-type EN10MB (Ethernet), snapshot length 262144
01:25:44.087295 ae:1c:f2:83:49:92 > ce:17:9c:59:71:2d, ethertype 802.1Q (0x8100), length 102: vlan 10, p 0, ethertype IPv4 (0x0800), 10.0.10.1 > 10.0.20.3: ICMP echo request, id 109, seq 1, length 64
01:25:44.087317 ce:17:9c:59:71:2d > c6:87:00:16:33:a9, ethertype 802.1Q (0x8100), length 102: vlan 20, p 0, ethertype IPv4 (0x0800), 10.0.10.1 > 10.0.20.3: ICMP echo request, id 109, seq 1, length 64
01:25:44.087346 c6:87:00:16:33:a9 > ce:17:9c:59:71:2d, ethertype 802.1Q (0x8100), length 102: vlan 20, p 0, ethertype IPv4 (0x0800), 10.0.20.3 > 10.0.10.1: ICMP echo reply, id 109, seq 1, length 64
01:25:44.087351 ce:17:9c:59:71:2d > ae:1c:f2:83:49:92, ethertype 802.1Q (0x8100), length 102: vlan 10, p 0, ethertype IPv4 (0x0800), 10.0.20.3 > 10.0.10.1: ICMP echo reply, id 109, seq 1, length 64
```

`-e` enseña la cabecera Ethernet, con la etiqueta. El mismo ping pasa **dos veces** por el mismo cable:

1. De `a` al router, con la etiqueta `vlan 10`. El switch se la puso al sacarlo por el trunk.
2. Del router a `c` (MAC `c6:87:…`), con la etiqueta `vlan 20`. El router lo recibió por `eth0.10`, lo enrutó y lo devolvió por `eth0.20`.

La respuesta hace el camino al revés. Por eso el TTL llega a 63: hubo un salto de router, aunque físicamente solo haya un cable. A esto se le llama **router-on-a-stick** («router en un palo»).

> 🛡️ **En seguridad:** las VLAN separan el tráfico en capa 2, pero no son un firewall. En cuanto un router las une, pasa todo lo que no filtres (reto 3). Dos buenas prácticas que has aplicado: sacar los puertos de la VLAN 1, la de serie, y no dejar VLAN sin etiqueta en los trunks. Sin ellas, un equipo puede enviar tramas con **doble etiqueta** y colarse en otra VLAN (*VLAN hopping*). Y `--privileged`, aunque aquí sea seguro porque Podman funciona sin root, no se usa en producción: le da al contenedor todos los permisos sobre el sistema.

## Verifica

Deja la caja con las dos VLAN y el router en el trunk:

```console
$ bash exercises/12-red-a-mano/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Añade un equipo `e` a ventas (VLAN 10) con la `10.0.10.5`. Comprueba que llega a `b` directamente y a `d` a través del router.
2. ⭐⭐ Captura el ping de `a` a `c` en dos sitios: en el puerto de acceso `pa` y en la `eth0` del router. ¿Dónde ves la etiqueta y dónde no? ¿Por qué?
3. ⭐⭐⭐ Pon un firewall en el router: ventas puede abrir conexiones hacia administración, pero administración no puede abrirlas hacia ventas. Las respuestas sí tienen que volver.
4. ⭐⭐⭐ Monta un segundo switch `br1`, únelo a `br0` con un cable trunk que lleve las dos VLAN, y enchufa en él un equipo `f` de administración (`10.0.20.6`). ¿Llega `f` a `d` sin pasar por el router?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Repite el bucle del paso 3 para un solo equipo, y la parte del paso 4 que mete un puerto en una VLAN.
- **2.** `tcpdump -e` en la caja para `pa`, y `ns r tcpdump -e` para la `eth0` del router.
- **3.** `nft` dentro de `r`, en el gancho `forward`. Recuerda el `ct state` del ejercicio 07.
- **4.** Un cable entre dos switches es un par veth con una punta en cada uno. Sus dos puntas tienen que ser trunk, como `pr`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `ip netns add e`, `ip link add pe type veth peer name eth0 netns e`, `ip link set pe master br0 up`, `bridge vlan add dev pe vid 10 pvid untagged`, `bridge vlan del dev pe vid 1`, y en `e`: `eth0` arriba, su IP y su ruta por defecto.
- **2.** En `pa` no hay etiqueta: es un puerto de acceso, y el switch la quita antes de entregar la trama. En la `eth0` del router sí: es la otra punta del trunk.
- **3.** Una tabla `inet` con una cadena `forward` (`policy accept`), una regla `ct state established,related accept` y otra `iifname eth0.20 oifname eth0.10 drop`.
- **4.** `ip link add br1 type bridge vlan_filtering 1`, un par `t0`/`t1` con `t0` en `br0` y `t1` en `br1`, las VLAN 10 y 20 en las dos puntas (sin la 1), y `f` como en el reto 1 pero en `br1` y en la VLAN 20. Sí llega, sin router: misma VLAN, aunque sean dos switches.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Los namespaces, cables y switches viven dentro de la caja: al borrarla, desaparecen.

```console
$ bash scripts/cleanup.sh -y
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `ip netns add X` · `ip netns list` · `ip netns del X` | Crear, listar y borrar namespaces de red |
| `ip netns exec X CMD` | Ejecutar un comando en un namespace (con root; en la caja, `ns X CMD`) |
| `nsenter --net=/run/netns/X CMD` | Lo mismo, sin montar `/sys` |
| `ip link add A type veth peer name B [netns X]` | Un cable: dos interfaces unidas |
| `ip link set IF netns X` | Llevar una interfaz a otro namespace |
| `ip link add br0 type bridge` · `ip link set IF master br0` | Un switch, y enchufarle un puerto |
| `bridge link` · `bridge fdb show` | Puertos del switch y su tabla de MAC |
| `ip link set br0 type bridge vlan_filtering 1` | Activar las VLAN en el switch |
| `bridge vlan add dev IF vid N [pvid untagged]` | Puerto trunk (etiquetado) o de acceso (`pvid untagged`) |
| `ip link add link eth0 name eth0.N type vlan id N` | Subinterfaz 802.1Q en un equipo |
| `tcpdump -e` | Ver la cabecera Ethernet, con las etiquetas de VLAN |
