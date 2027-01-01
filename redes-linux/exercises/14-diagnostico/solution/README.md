# Soluciones · 14

Los caudales dependen de tu máquina, pero las proporciones se mantienen.

## Las averías del paso 6

`averias.sh` (en esta carpeta) las aplica y arregla una tras otra; lo usa la prueba automática del taller. Aquí, el diagnóstico de cada una.

**Avería 2.** El router contesta, pero la web no:

```console
$ podman exec rl-pc4 ping -c1 -W2 10.20.1.254
PING 10.20.1.254 (10.20.1.254) 56(84) bytes of data.
64 bytes from 10.20.1.254: icmp_seq=1 ttl=64 time=0.077 ms

--- 10.20.1.254 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.077/0.077/0.077/0.000 ms
$ podman exec rl-pc4 curl -sS --max-time 3 http://10.10.2.10/
curl: (7) Failed to connect to 10.10.2.10 port 80 after 0 ms: Could not connect to server
$ podman exec rl-pc4 ip route
10.20.1.0/24 dev eth0 proto kernel scope link src 10.20.1.10 
$ podman exec rl-pc4 ip route add default via 10.20.1.254
```

Capas 1 a 3 bien; en la 4 falta la ruta por defecto. `after 0 ms` es la pista: el fallo es local, el paquete ni siquiera salió.

**Avería 3.** `pc4` tiene IP y ruta, pero el ping a `srv` se pierde sin ningún mensaje de error:

```console
$ podman exec rl-pc4 ping -c1 -W2 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms

$ podman exec rl-pc4 traceroute -n -w1 -m3 10.10.2.10
traceroute to 10.10.2.10 (10.10.2.10), 3 hops max, 60 byte packets
 1  * * *
 2  * * *
 3  * * *
$ podman exec rl-router2 sysctl net.ipv4.ip_forward
net.ipv4.ip_forward = 0
$ podman exec rl-router2 sysctl -w net.ipv4.ip_forward=1
net.ipv4.ip_forward = 1
```

Ni siquiera aparece el salto 1. Un Linux con `ip_forward=0` descarta lo que no es para él antes de mirar el TTL, así que tampoco contesta a `traceroute`. Cuando el primer salto ya no responde, el problema está en el primer router.

**Avería 4.** El ping va y la web no, y desde la oficina sí carga:

```console
$ podman exec rl-pc4 ping -c1 -W2 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.
64 bytes from 10.10.2.10: icmp_seq=1 ttl=62 time=0.111 ms

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.111/0.111/0.111/0.000 ms
$ podman exec rl-pc4 curl -sS --max-time 3 http://10.10.2.10/
curl: (28) Connection timed out after 3002 milliseconds
$ podman exec rl-pc1 curl -sS --max-time 3 http://10.10.2.10/
Hola desde srv
$ podman exec rl-srv nft list ruleset
table ip filtro {
	chain entrada {
		type filter hook input priority filter; policy accept;
		ip saddr 10.20.0.0/16 tcp dport 80 drop
	}
}
$ podman exec rl-srv nft delete table ip filtro
```

El servicio funciona (desde `pc1` carga) y la red también (el ping llega): algo descarta solo lo que viene de la sede 2 al puerto 80. `timed out` y no `Connection refused`: es un `drop`, como el «filtrado» del ejercicio 06.

**Avería 5.** Desde la oficina:

```console
$ podman exec rl-pc1 ping -c1 -W2 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.
From 10.10.1.254 icmp_seq=1 Destination Net Unreachable

--- 10.20.1.10 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms

$ podman exec rl-router ip route
10.10.1.0/24 dev lan proto kernel scope link src 10.10.1.254 
10.10.2.0/24 dev dmz proto kernel scope link src 10.10.2.254 
10.99.1.0/30 dev enlace1 proto kernel scope link src 10.99.1.1 
10.99.2.0/30 dev enlace2 proto kernel scope link src 10.99.2.1 
$ podman exec rl-router2 vtysh -c 'show running-config' | sed -n '/^router ospf/,/^exit/p'
router ospf
 ospf router-id 2.2.2.2
 network 10.99.0.0/16 area 0
exit
$ podman exec rl-router2 vtysh -c 'conf t' -c 'router ospf' -c 'network 10.20.0.0/16 area 0'
$ podman exec rl-pc1 ping -c1 -W2 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.
64 bytes from 10.20.1.10: icmp_seq=1 ttl=62 time=0.106 ms

--- 10.20.1.10 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.106/0.106/0.106/0.000 ms
```

El router de la oficina perdió la ruta `proto ospf`. Los vecinos siguen en `Full` (el `network 10.99.0.0/16` sigue ahí), pero `router2` ya no anuncia su red. Si justo después de arreglarlo el ping aún falla, espera unos segundos: tras varios cambios seguidos, FRR espacia sus cálculos de rutas (hasta 5 s). Es el fallo típico después de «limpiar» la configuración de un router.

## Retos

**1.** `-R` (*reverse*) le pide al servidor que sea él quien envíe:

```console
$ podman exec rl-router tc qdisc add dev enlace1 root netem delay 20ms rate 50mbit
$ podman exec rl-router2 tc qdisc add dev enlace1 root netem delay 20ms rate 50mbit
$ podman exec rl-pc1 iperf3 -c 10.20.1.10 -t 5 -R | tail -4
[  5]   0.00-5.04   sec  31.5 MBytes  52.4 Mbits/sec    0            sender
[  5]   0.00-5.00   sec  27.8 MBytes  46.5 Mbits/sec                  receiver

iperf Done.
```

Lo mismo que a la ida, porque los dos routers limitan su salida igual. Muchas conexiones reales no son simétricas (ADSL, fibra doméstica, 4G): por eso conviene medir siempre los dos sentidos.

**2.**

```console
$ podman exec rl-router tc qdisc change dev enlace1 root netem delay 100ms rate 50mbit loss 2%
$ podman exec rl-router2 tc qdisc change dev enlace1 root netem delay 100ms rate 50mbit
$ podman exec rl-pc1 iperf3 -c 10.20.1.10 -t 8 | tail -4
[  5]   0.00-8.00   sec  1.25 MBytes  1.31 Mbits/sec   28            sender
[  5]   0.00-8.77   sec  1.00 MBytes   957 Kbits/sec                  receiver

iperf Done.
```

Menos de 1 Mbit/s, frente a los 2,5 con 20 ms. TCP solo agranda su ventana cuando le llega la confirmación de lo enviado, una vez por cada ida y vuelta. Con 200 ms por vuelta, cada recuperación tras una pérdida dura cinco veces más. Por eso un enlace intercontinental o por satélite con un poco de pérdida se siente mucho peor que uno cercano con la misma pérdida.

**3.** OSPF elige por coste, no por calidad: mientras los saludos lleguen, para él `enlace1` está perfecto. Súbele el coste en los dos routers para que gane `enlace2`:

```console
$ podman exec rl-router tc qdisc change dev enlace1 root netem delay 20ms rate 50mbit loss 2%
$ podman exec rl-router2 tc qdisc change dev enlace1 root netem delay 20ms rate 50mbit
$ podman exec rl-pc1 iperf3 -c 10.20.1.10 -t 5 | tail -4
[  5]   0.00-5.00   sec  5.12 MBytes  8.60 Mbits/sec   71            sender
[  5]   0.00-5.04   sec  3.50 MBytes  5.82 Mbits/sec                  receiver

iperf Done.
$ podman exec rl-router vtysh -c 'conf t' -c 'interface enlace1' -c 'ip ospf cost 200'
$ podman exec rl-router2 vtysh -c 'conf t' -c 'interface enlace1' -c 'ip ospf cost 200'
$ podman exec rl-router ip route show 10.20.1.0/24
10.20.1.0/24 nhid 25 via 10.99.2.2 dev enlace2 proto ospf metric 20 
$ podman exec rl-pc1 iperf3 -c 10.20.1.10 -t 5 | tail -4
[  5]   0.00-5.00   sec  35.9 GBytes  61.7 Gbits/sec    0            sender
[  5]   0.00-5.00   sec  35.9 GBytes  61.7 Gbits/sec                  receiver

iperf Done.
```

Recuperado, y de sobra: `enlace2` no tiene `netem`. Para dejarlo todo como estaba:

```console
$ podman exec rl-router vtysh -c 'conf t' -c 'interface enlace1' -c 'ip ospf cost 10'
$ podman exec rl-router2 vtysh -c 'conf t' -c 'interface enlace1' -c 'ip ospf cost 10'
$ podman exec rl-router tc qdisc del dev enlace1 root
$ podman exec rl-router2 tc qdisc del dev enlace1 root
$ podman exec rl-router ip route show 10.20.1.0/24
10.20.1.0/24 nhid 22 via 10.99.1.2 dev enlace1 proto ospf metric 20 
```

En una red real, este cambio lo hace el equipo de operaciones al ver la pérdida en su monitorización. Algunos routers pueden hacerlo solos, midiendo la calidad de cada enlace; OSPF por sí mismo no.
