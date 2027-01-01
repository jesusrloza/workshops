# Soluciones · 13

**1.** El coste de `enlace2` tiene que quedar por debajo del de `enlace1` (10) en los **dos** routers: cada uno decide solo por dónde sale su tráfico, y si cambias uno solo, la ida va por un enlace y la vuelta por el otro.

```console
$ podman exec rl-router vtysh -c 'conf t' -c 'interface enlace2' -c 'ip ospf cost 5'
$ podman exec rl-router2 vtysh -c 'conf t' -c 'interface enlace2' -c 'ip ospf cost 5'
$ podman exec rl-router ip route show 10.20.1.0/24
10.20.1.0/24 nhid 24 via 10.99.2.2 dev enlace2 proto ospf metric 20 
$ podman exec rl-router2 ip route show 10.10.1.0/24
10.10.1.0/24 nhid 19 via 10.99.2.1 dev enlace2 proto ospf metric 20 
$ podman exec rl-pc1 traceroute -n 10.20.1.10
traceroute to 10.20.1.10 (10.20.1.10), 30 hops max, 60 byte packets
 1  10.10.1.254  0.745 ms  0.647 ms  0.611 ms
 2  10.99.2.2  0.580 ms  0.522 ms  0.487 ms
 3  10.20.1.10  0.453 ms  0.385 ms  0.345 ms
```

Para dejarlo como estaba:

```console
$ podman exec rl-router vtysh -c 'conf t' -c 'interface enlace2' -c 'ip ospf cost 100'
$ podman exec rl-router2 vtysh -c 'conf t' -c 'interface enlace2' -c 'ip ospf cost 100'
$ podman exec rl-router ip route show 10.20.1.0/24
10.20.1.0/24 nhid 22 via 10.99.1.2 dev enlace1 proto ospf metric 20 
```

Así se hace un mantenimiento de verdad: antes de desconectar un enlace se le sube el coste, el tráfico se pasa al otro sin esperar ningún `dead-interval`, y después ya se puede tocar el cable.

**2.**

```console
$ podman exec rl-router2 vtysh -c 'conf t' -c 'interface enlace1' -c 'ip ospf hello-interval 5'
$ podman exec rl-router vtysh -c 'show ip ospf neighbor'

Neighbor ID     Pri State           Up Time         Dead Time Address         Interface                        RXmtL RqstL DBsmL
2.2.2.2           1 Full/-          1m45s              7.380s 10.99.2.2       enlace2:10.99.2.1                    0     0     0

```

El vecino por `enlace1` desapareció, y el tráfico pasó a `enlace2`. OSPF solo forma adyacencia si los dos lados tienen el mismo `hello` y el mismo `dead`: si no, descarta los saludos del otro. Para descubrirlo, compara la interfaz en los dos routers:

```console
$ podman exec rl-router vtysh -c 'show ip ospf interface enlace1' | grep Hello
  Timer intervals configured, Hello 2s, Dead 8s, Wait 8s, Retransmit 5
    Hello due in 0.707s
$ podman exec rl-router2 vtysh -c 'show ip ospf interface enlace1' | grep Hello
  Timer intervals configured, Hello 5s, Dead 8s, Wait 8s, Retransmit 5
    Hello due in 4.639s
```

Lo mismo pasa si no coinciden el área, la máscara de la red (en redes que no son `point-to-point`), la MTU o la clave de autenticación. Es de las primeras cosas que se revisan cuando un vecino no sube. El arreglo:

```console
$ podman exec rl-router2 vtysh -c 'conf t' -c 'interface enlace1' -c 'ip ospf hello-interval 2'
$ podman exec rl-router vtysh -c 'show ip ospf neighbor'

Neighbor ID     Pri State           Up Time         Dead Time Address         Interface                        RXmtL RqstL DBsmL
2.2.2.2           1 Full/-          7.635s             7.897s 10.99.1.2       enlace1:10.99.1.1                    0     0     0
2.2.2.2           1 Full/-          1m53s              6.942s 10.99.2.2       enlace2:10.99.2.1                    0     0     0

```

**3.** Una interfaz `dummy` es una tarjeta de red sin cable: sirve para tener una dirección y una red sin conectar nada.

```console
$ podman exec rl-router2 ip link add impresoras type dummy
$ podman exec rl-router2 ip addr add 10.20.2.1/24 dev impresoras
$ podman exec rl-router2 ip link set impresoras up
$ podman exec rl-router ip route show 10.20.2.0/24
10.20.2.0/24 nhid 22 via 10.99.1.2 dev enlace1 proto ospf metric 20 
$ podman exec rl-pc1 ping -c1 -W2 10.20.2.1
PING 10.20.2.1 (10.20.2.1) 56(84) bytes of data.
64 bytes from 10.20.2.1: icmp_seq=1 ttl=63 time=0.087 ms

--- 10.20.2.1 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.087/0.087/0.087/0.000 ms
```

No tocaste `router`: `10.20.2.1` está dentro de `network 10.20.0.0/16 area 0`, así que `router2` empezó a anunciar la red en cuanto la interfaz se levantó. Es la gran ventaja frente a las rutas estáticas: una red nueva se configura en un solo sitio. (En una red de verdad, la marcarías también como pasiva: `ip ospf passive` en `impresoras`.)

Para borrarla, y la ruta desaparece también de `router`:

```console
$ podman exec rl-router2 ip link del impresoras
$ podman exec rl-router ip route show 10.20.2.0/24
```
