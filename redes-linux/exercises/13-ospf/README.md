# 13 · OSPF: dos sedes que se encuentran solas

> **Objetivo:** unir la oficina con una segunda sede por dos enlaces, uno principal y otro de respaldo, y dejar que los routers descubran las rutas solos con OSPF. Después cortarás el enlace principal para ver cómo la red se reorganiza sin que toques nada.

![Dos sedes unidas por dos enlaces: enlace1 con coste 10 y enlace2 con coste 100; OSPF elige el más barato y, si cae, el otro](../../docs/assets/diagrams/ospf.svg)

Hasta ahora todas las rutas las escribiste a mano (`ip route add`). Con dos redes y un router es fácil. Con diez sedes, cada una con varias redes y dos caminos hacia las demás, son cientos de rutas, y si un enlace cae nadie las cambia: el tráfico sigue yendo al cable cortado. Un **protocolo de enrutamiento dinámico** resuelve las dos cosas: los routers se cuentan unos a otros qué redes tienen y qué enlaces funcionan, y cada uno calcula sus rutas. **OSPF** es el más usado dentro de una organización. Aquí lo corre **FRR**, el software de enrutamiento libre que llevan muchos routers basados en Linux.

## Antes de empezar

Partes de la oficina del ejercicio 04: `pc1` y `pc2` en la LAN, `srv` en la DMZ y el router entre las dos. Si vienes del 12, reconstrúyela:

```console
$ bash scripts/escenario.sh 04
$ bash exercises/13-ospf/check.sh --pre
```

## Pasos

### Paso 1 — Dos sedes, dos caminos

La sede 2 tiene su propia red (`rl-sede2`, `10.20.1.0/24`), su router (`router2`) y un equipo (`pc4`). Las dos sedes se unen por dos enlaces, cada uno una red diminuta con solo dos direcciones útiles (`/30`), una para cada router:

| Red | Rango | `router` | `router2` | Papel |
|---|---|---|---|---|
| `rl-enlace1` | `10.99.1.0/30` | `.1` | `.2` | Principal |
| `rl-enlace2` | `10.99.2.0/30` | `.1` | `.2` | Respaldo |
| `rl-sede2` | `10.20.1.0/24` | — | `.254` | La red de la sede 2 (`pc4` es la `.10`) |

```console
$ bash scripts/red.sh rl-enlace1
+ podman network create --internal --disable-dns --ipam-driver none --label lab.workshop=redes-linux rl-enlace1
✔ red rl-enlace1 lista
$ bash scripts/red.sh rl-enlace2
+ podman network create --internal --disable-dns --ipam-driver none --label lab.workshop=redes-linux rl-enlace2
✔ red rl-enlace2 lista
$ bash scripts/red.sh rl-sede2
+ podman network create --internal --disable-dns --ipam-driver none --label lab.workshop=redes-linux rl-sede2
✔ red rl-sede2 lista
```

El router necesita dos patas más. Podman no puede añadir una interfaz con nombre a un equipo que ya existe, así que se vuelve a crear, como en el ejercicio 07. Esta vez con `--frr`:

```console
$ podman rm -f rl-router
rl-router
$ bash scripts/equipo.sh --frr router rl-lan:lan rl-dmz:dmz rl-enlace1:enlace1 rl-enlace2:enlace2
+ podman run -d --name rl-router --hostname router --cap-add NET_ADMIN,NET_RAW,SYS_ADMIN --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-lan:interface_name=lan --network rl-dmz:interface_name=dmz --network rl-enlace1:interface_name=enlace1 --network rl-enlace2:interface_name=enlace2 localhost/rl-net:1
✔ equipo router listo. Entra con:  podman exec -it rl-router sh
$ bash scripts/equipo.sh --frr router2 rl-sede2:sede2 rl-enlace1:enlace1 rl-enlace2:enlace2
+ podman run -d --name rl-router2 --hostname router2 --cap-add NET_ADMIN,NET_RAW,SYS_ADMIN --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-sede2:interface_name=sede2 --network rl-enlace1:interface_name=enlace1 --network rl-enlace2:interface_name=enlace2 localhost/rl-net:1
✔ equipo router2 listo. Entra con:  podman exec -it rl-router2 sh
$ bash scripts/equipo.sh pc4 rl-sede2
+ podman run -d --name rl-pc4 --hostname pc4 --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-sede2:interface_name=eth0 localhost/rl-net:1
✔ equipo pc4 listo. Entra con:  podman exec -it rl-pc4 sh
```

`--frr` añade la capacidad `SYS_ADMIN`: FRR se niega a arrancar sin ella. En Podman sin root solo vale dentro del contenedor, no en tu máquina.

Las direcciones. El router recién creado no tiene ninguna:

```console
$ podman exec rl-router ip addr add 10.10.1.254/24 dev lan
$ podman exec rl-router ip addr add 10.10.2.254/24 dev dmz
$ podman exec rl-router ip addr add 10.99.1.1/30 dev enlace1
$ podman exec rl-router ip addr add 10.99.2.1/30 dev enlace2
$ podman exec rl-router sysctl -w net.ipv4.ip_forward=1
net.ipv4.ip_forward = 1
$ podman exec rl-router2 ip addr add 10.20.1.254/24 dev sede2
$ podman exec rl-router2 ip addr add 10.99.1.2/30 dev enlace1
$ podman exec rl-router2 ip addr add 10.99.2.2/30 dev enlace2
$ podman exec rl-router2 sysctl -w net.ipv4.ip_forward=1
net.ipv4.ip_forward = 1
$ podman exec rl-pc4 ip addr add 10.20.1.10/24 dev eth0
$ podman exec rl-pc4 ip route add default via 10.20.1.254
```

¿Sigue funcionando la oficina?

```console
$ podman exec rl-pc1 ping -c2 -W2 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.

--- 10.10.2.10 ping statistics ---
2 packets transmitted, 0 received, 100% packet loss, time 1004ms

```

No. El router nuevo tiene las mismas IPs, pero **otra MAC**, y `pc1` y `srv` guardan en su tabla ARP la del router viejo (ejercicio 03). El router se anuncia con un ARP gratuito en cada red, como en el 07:

```console
$ podman exec rl-router arping -U -c1 -I lan 10.10.1.254
ARPING 10.10.1.254 from 10.10.1.254 lan
Sent 1 probes (1 broadcast(s))
Received 0 response(s)
$ podman exec rl-router arping -U -c1 -I dmz 10.10.2.254
ARPING 10.10.2.254 from 10.10.2.254 dmz
Sent 1 probes (1 broadcast(s))
Received 0 response(s)
$ podman exec rl-pc1 ping -c2 -W2 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.
64 bytes from 10.10.2.10: icmp_seq=1 ttl=63 time=0.167 ms
64 bytes from 10.10.2.10: icmp_seq=2 ttl=63 time=0.081 ms

--- 10.10.2.10 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1034ms
rtt min/avg/max/mdev = 0.081/0.124/0.167/0.043 ms
```

`Received 0 response(s)` es lo normal: un ARP gratuito no pide respuesta, solo avisa.

### Paso 2 — Sin rutas, la sede 2 no existe

Los dos routers se ven por el enlace, porque comparten red:

```console
$ podman exec rl-router ping -c1 -W2 10.99.1.2
PING 10.99.1.2 (10.99.1.2) 56(84) bytes of data.
64 bytes from 10.99.1.2: icmp_seq=1 ttl=64 time=0.128 ms

--- 10.99.1.2 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.128/0.128/0.128/0.000 ms
```

Pero desde la oficina, la sede 2 no existe:

```console
$ podman exec rl-pc1 ping -c2 -W2 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.
From 10.10.1.254 icmp_seq=1 Destination Net Unreachable
From 10.10.1.254 icmp_seq=2 Destination Net Unreachable

--- 10.20.1.10 ping statistics ---
2 packets transmitted, 0 received, +2 errors, 100% packet loss, time 1019ms

$ podman exec rl-router ip route
10.10.1.0/24 dev lan proto kernel scope link src 10.10.1.254 
10.10.2.0/24 dev dmz proto kernel scope link src 10.10.2.254 
10.99.1.0/30 dev enlace1 proto kernel scope link src 10.99.1.1 
10.99.2.0/30 dev enlace2 proto kernel scope link src 10.99.2.1 
```

El router solo conoce las redes en las que tiene una pata (`proto kernel`). `10.20.1.0/24` no está, así que contesta con el ICMP *Net Unreachable* del ejercicio 05. Podrías arreglarlo con `ip route add 10.20.1.0/24 via 10.99.1.2`, y otra ruta de vuelta en `router2`. Pero si `enlace1` se cae, esas rutas siguen apuntando a él, y alguien tendría que cambiarlas a mano.

### Paso 3 — FRR: cada router cuenta lo que tiene

FRR son varios programas: `zebra` habla con el kernel (instala y quita rutas), `ospfd` habla OSPF con los vecinos, y `watchfrr` los vigila y los vuelve a arrancar si uno se cae. Se configuran en un solo archivo. El de `router` es [`router.conf`](router.conf); lo importante:

```text
interface enlace1
 ip ospf network point-to-point
 ip ospf hello-interval 2
 ip ospf dead-interval 8
 ip ospf cost 10
!
interface enlace2
 ...
 ip ospf cost 100
!
interface lan
 ip ospf passive
!
router ospf
 ospf router-id 1.1.1.1
 network 10.10.0.0/16 area 0
 network 10.99.0.0/16 area 0
```

| Línea | Qué hace |
|---|---|
| `network 10.10.0.0/16 area 0` | Toda interfaz con una dirección dentro de ese rango entra en OSPF: el router anuncia su red y busca vecinos por ella. `area 0` es la zona principal; las redes grandes se dividen en áreas, aquí basta con una |
| `ospf router-id 1.1.1.1` | El nombre del router dentro de OSPF. Tiene forma de IP, pero no tiene por qué ser una de sus direcciones |
| `ip ospf cost 10` / `100` | El **coste** de usar ese enlace. Para cada destino, OSPF suma los costes del camino y se queda con el más barato. Por eso `enlace2` es el respaldo |
| `ip ospf hello-interval 2` | Cada 2 s el router saluda por esa interfaz (*hello*) |
| `ip ospf dead-interval 8` | Si en 8 s no oye a un vecino, lo da por caído. Los valores normales son 10 y 40; aquí, más cortos para no esperar |
| `ip ospf network point-to-point` | En el enlace solo hay dos routers. En una red con muchos, OSPF elige primero un router designado (DR), y eso añade unos 40 s de espera |
| `ip ospf passive` | En la LAN y la DMZ no hay routers: se anuncia la red, pero no se envían saludos. Así nadie en la LAN puede hacerse pasar por router (ver la nota de seguridad) |

El de `router2` ([`router2.conf`](router2.conf)) es igual, con `router-id 2.2.2.2`, su red `10.20.0.0/16` y `sede2` como pasiva. Cópialos y activa `ospfd`, que en el archivo `daemons` viene apagado:

```console
$ podman cp exercises/13-ospf/router.conf rl-router:/etc/frr/frr.conf
$ podman cp exercises/13-ospf/router2.conf rl-router2:/etc/frr/frr.conf
$ podman exec rl-router sed -i 's/^ospfd=no/ospfd=yes/' /etc/frr/daemons
$ podman exec rl-router2 sed -i 's/^ospfd=no/ospfd=yes/' /etc/frr/daemons
```

Arranca FRR en los dos. Escribe bastantes líneas de registro, así que van a un archivo; la última debe decir `Started watchfrr`:

```console
$ podman exec rl-router sh -c '/usr/lib/frr/frrinit.sh start > /var/log/frr.log 2>&1'
$ podman exec rl-router2 sh -c '/usr/lib/frr/frrinit.sh start > /var/log/frr.log 2>&1'
$ podman exec rl-router tail -1 /var/log/frr.log
Started watchfrr
```

> ⚠️ Arranca FRR **una sola vez** por router. Para cambiar la configuración después, usa `vtysh` (lo verás en los retos); reiniciarlo dentro del contenedor (`frrinit.sh restart`) se queda colgado. En el registro verás avisos como `FD Limit set … stupidly large`, `RTM_DELQDISC … Operation not permitted` y `Disabling MPLS support`: son inofensivos en el laboratorio.

### Paso 4 — Los vecinos

`vtysh` es la consola de FRR: los mismos comandos que en un router de Cisco o de Juniper. Justo después de arrancar:

```console
$ podman exec rl-router vtysh -c 'show ip ospf neighbor'

Neighbor ID     Pri State           Up Time         Dead Time Address         Interface                        RXmtL RqstL DBsmL
2.2.2.2           1 Init/-          0.081s             7.918s 10.99.1.2       enlace1:10.99.1.1                    0     0     0
2.2.2.2           1 Init/-          0.081s             7.918s 10.99.2.2       enlace2:10.99.2.1                    0     0     0
```

Unos segundos después:

```console
$ sleep 6
$ podman exec rl-router vtysh -c 'show ip ospf neighbor'

Neighbor ID     Pri State           Up Time         Dead Time Address         Interface                        RXmtL RqstL DBsmL
2.2.2.2           1 Full/-          6.415s             7.807s 10.99.1.2       enlace1:10.99.1.1                    0     0     0
2.2.2.2           1 Full/-          6.415s             7.807s 10.99.2.2       enlace2:10.99.2.1                    0     0     0
```

El mismo vecino (`2.2.2.2`, el `router-id` de `router2`) aparece dos veces, una por enlace. Los estados que verás:

| Estado | Qué pasa |
|---|---|
| `Init` | Oigo tus saludos, pero tú aún no me has nombrado en los tuyos |
| `2-Way` | Los dos nos oímos |
| `ExStart` · `Exchange` · `Loading` | Nos pasamos lo que sabe cada uno de la red |
| `Full` | Los dos tenemos el mismo mapa. Es el estado bueno |

`Dead Time` es la cuenta atrás: baja desde 8 s y vuelve a empezar con cada saludo que llega. `/-` en el estado significa que en este enlace no hay router designado (por `point-to-point`).

### Paso 5 — Las rutas que aprendió

```console
$ podman exec rl-router ip route
10.10.1.0/24 dev lan proto kernel scope link src 10.10.1.254 
10.10.2.0/24 dev dmz proto kernel scope link src 10.10.2.254 
10.20.1.0/24 nhid 22 via 10.99.1.2 dev enlace1 proto ospf metric 20 
10.99.1.0/30 dev enlace1 proto kernel scope link src 10.99.1.1 
10.99.2.0/30 dev enlace2 proto kernel scope link src 10.99.2.1 
$ podman exec rl-router2 ip route
10.10.1.0/24 nhid 17 via 10.99.1.1 dev enlace1 proto ospf metric 20 
10.10.2.0/24 nhid 17 via 10.99.1.1 dev enlace1 proto ospf metric 20 
10.20.1.0/24 dev sede2 proto kernel scope link src 10.20.1.254 
10.99.1.0/30 dev enlace1 proto kernel scope link src 10.99.1.2 
10.99.2.0/30 dev enlace2 proto kernel scope link src 10.99.2.2 
```

Nadie escribió esas rutas: `proto ospf` dice que las instaló FRR. Cada router aprendió las redes del otro, y las dos van por `enlace1`. (El `metric 20` no es el coste de OSPF: FRR marca así todas las rutas que instala.) Desde la oficina:

```console
$ podman exec rl-pc1 traceroute -n 10.20.1.10
traceroute to 10.20.1.10 (10.20.1.10), 30 hops max, 60 byte packets
 1  10.10.1.254  0.797 ms  0.702 ms  0.669 ms
 2  10.99.1.2  0.614 ms  0.561 ms  0.526 ms
 3  10.20.1.10  0.496 ms  0.387 ms  0.347 ms
```

Los costes, en la tabla de OSPF:

```console
$ podman exec rl-router vtysh -c 'show ip ospf route'
============ OSPF network routing table ============
N    10.10.1.0/24          [10] area: 0.0.0.0
                           directly attached to lan
N    10.10.2.0/24          [10] area: 0.0.0.0
                           directly attached to dmz
N    10.20.1.0/24          [20] area: 0.0.0.0
                           via 10.99.1.2, enlace1
N    10.99.1.0/30          [10] area: 0.0.0.0
                           directly attached to enlace1
N    10.99.2.0/30          [100] area: 0.0.0.0
                           directly attached to enlace2

============ OSPF router routing table =============

============ OSPF external routing table ===========

```

`[20]` para la sede 2: 10 de `enlace1` más 10 de la interfaz `sede2` de `router2`, que tiene el coste por defecto. Por `enlace2` costaría 100 + 10 = 110.

### Paso 6 — Se corta el cable

Deja a `pc1` haciendo ping a `pc4` cada medio segundo, en segundo plano, y corta `enlace1` por el lado de `router2`, como si alguien desenchufara el cable lejos de `router`:

```console
$ podman exec -d rl-pc1 sh -c 'ping -i 0.5 -c 40 -W1 10.20.1.10 > /tmp/corte.txt'
$ podman exec rl-router2 ip link set enlace1 down
$ podman exec rl-router vtysh -c 'show ip ospf neighbor'

Neighbor ID     Pri State           Up Time         Dead Time Address         Interface                        RXmtL RqstL DBsmL
2.2.2.2           1 Full/-          18.446s            6.135s 10.99.1.2       enlace1:10.99.1.1                    0     0     0
2.2.2.2           1 Full/-          18.446s            6.135s 10.99.2.2       enlace2:10.99.2.1                    0     0     0

$ podman exec rl-router ip route show 10.20.1.0/24
10.20.1.0/24 nhid 22 via 10.99.1.2 dev enlace1 proto ospf metric 20 
```

`router` todavía no se ha enterado: su interfaz sigue levantada, y el vecino por `enlace1` aún está `Full`. Pero ya no llegan saludos, y el `Dead Time` de ese vecino baja sin volver a empezar. Espera a que llegue a cero:

```console
$ sleep 8
$ podman exec rl-router vtysh -c 'show ip ospf neighbor'

Neighbor ID     Pri State           Up Time         Dead Time Address         Interface                        RXmtL RqstL DBsmL
2.2.2.2           1 Full/-          26.684s            7.898s 10.99.2.2       enlace2:10.99.2.1                    0     0     0

$ podman exec rl-router ip route show 10.20.1.0/24
10.20.1.0/24 nhid 24 via 10.99.2.2 dev enlace2 proto ospf metric 20 
$ podman exec rl-pc1 traceroute -n 10.20.1.10
traceroute to 10.20.1.10 (10.20.1.10), 30 hops max, 60 byte packets
 1  10.10.1.254  0.070 ms  0.019 ms  0.015 ms
 2  10.99.2.2  0.039 ms  0.020 ms  0.017 ms
 3  10.20.1.10  0.038 ms  0.022 ms  0.022 ms
```

Al vencer el `dead-interval`, `router` borró al vecino de `enlace1`, recalculó y cambió la ruta a `enlace2`. Nadie tocó una sola ruta. ¿Cuánto se perdió? Espera a que el ping termine (20 s en total):

```console
$ sleep 12
$ podman exec rl-pc1 tail -3 /tmp/corte.txt
--- 10.20.1.10 ping statistics ---
40 packets transmitted, 26 received, 35% packet loss, time 19655ms
rtt min/avg/max/mdev = 0.094/0.102/0.113/0.005 ms
```

14 pings perdidos, a dos por segundo: unos 7 segundos sin servicio, lo que tardó en vencer el `dead-interval`. A eso se le llama **tiempo de convergencia**. Con los valores normales (40 s) habrían sido casi 40 segundos. Las redes que no pueden esperar tanto añaden **BFD**, un protocolo que detecta la caída en milisegundos y avisa a OSPF.

### Paso 7 — Vuelve el cable

```console
$ podman exec rl-router2 ip link set enlace1 up
$ sleep 3
$ podman exec rl-router ip route show 10.20.1.0/24
10.20.1.0/24 nhid 22 via 10.99.1.2 dev enlace1 proto ospf metric 20 
```

En un par de segundos los routers vuelven a saludarse por `enlace1`, llegan a `Full` y la ruta regresa al camino barato.

> 🛡️ **En seguridad:** OSPF cree lo que le cuentan sus vecinos. Si un equipo de la LAN pudiera hablar OSPF con el router, podría anunciar una ruta falsa (por ejemplo, una ruta por defecto hacia sí mismo) y desviar el tráfico de toda la organización. Las defensas: `ip ospf passive` en las redes donde no hay routers (por eso `lan`, `dmz` y `sede2` lo son), y autenticación en los enlaces entre routers (`ip ospf authentication message-digest` con una clave compartida), para que solo los routers que la conocen formen adyacencia.

## Verifica

Deja las dos sedes con OSPF, los vecinos en `Full` por los dos enlaces y el tráfico por `enlace1`:

```console
$ bash exercises/13-ospf/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Haz que el tráfico entre las sedes vaya por `enlace2` **sin cortar nada**, cambiando costes con `vtysh`. Comprueba el camino en los dos sentidos. Después, déjalo como estaba.
2. ⭐⭐ En `router2`, cambia el `hello-interval` de `enlace1` a 5 segundos. ¿Qué le pasa al vecino? ¿Cómo lo descubrirías si no supieras qué cambió? Después, arréglalo.
3. ⭐⭐⭐ En la sede 2 aparece una red nueva para las impresoras, `10.20.2.0/24`, con `router2` en la `.1`. Créala **sin tocar `router`** y comprueba que `pc1` llega a `10.20.2.1`. Pista: una interfaz `dummy` hace de red sin cable. Después, bórrala.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `vtysh` acepta varios `-c` seguidos, como si los escribieras en su consola: `conf t`, después `interface …`, después el cambio. Cada router decide solo por dónde **sale** su tráfico.
- **2.** Compara `show ip ospf interface enlace1` en los dos routers.
- **3.** `ip link add NOMBRE type dummy`. ¿Entra su dirección en algún `network … area 0` de `router2.conf`?

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `podman exec rl-router vtysh -c 'conf t' -c 'interface enlace2' -c 'ip ospf cost 5'`, y lo mismo en `router2` (si no, la ida va por un enlace y la vuelta por el otro). Para deshacerlo, `ip ospf cost 100` en los dos.
- **2.** El vecino por `enlace1` desaparece: OSPF exige que los dos lados tengan los mismos `hello` y `dead`. Arréglalo con `ip ospf hello-interval 2` en `router2`.
- **3.** En `router2`: `ip link add impresoras type dummy`, `ip addr add 10.20.2.1/24 dev impresoras` e `ip link set impresoras up`. Como `10.20.2.1` está dentro de `10.20.0.0/16`, OSPF la anuncia sola. Para borrarla, `ip link del impresoras`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

El ejercicio 14 parte de esta misma red de dos sedes: si lo vas a hacer, no borres nada. Si no:

```console
$ bash scripts/cleanup.sh -y
```

`bash scripts/escenario.sh 13` reconstruye las dos sedes tal como quedan al final de este ejercicio.

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `bash scripts/equipo.sh --frr …` | Crear un equipo que pueda correr FRR |
| `sed -i 's/^ospfd=no/ospfd=yes/' /etc/frr/daemons` | Activar `ospfd` |
| `/usr/lib/frr/frrinit.sh start` | Arrancar FRR (una vez por router) |
| `vtysh -c 'show ip ospf neighbor'` | Vecinos OSPF y su estado |
| `vtysh -c 'show ip ospf route'` | Las rutas que calculó OSPF, con su coste |
| `vtysh -c 'show ip ospf interface IF'` | Coste, temporizadores y tipo de red de una interfaz |
| `vtysh -c 'conf t' -c 'interface IF' -c 'ip ospf cost N'` | Cambiar la configuración en vivo |
| `ip route` (`proto ospf`) | Las rutas que FRR instaló en el kernel |
