# 14 · Rendimiento y diagnóstico: medir antes de opinar

> **Objetivo:** medir el enlace entre las dos sedes, convertirlo en una WAN realista (retardo, ancho de banda limitado y algo de pérdida) y ver cómo responde cada medida. Después, resolver cinco averías con un método: de la capa más baja a la más alta, sin saltarse ninguna.

![El enlace entre sedes como una WAN: netem añade 20 ms de retardo en cada sentido, limita a 50 Mbit/s y pierde un 2 % de los paquetes](../../docs/assets/diagrams/wan.svg)

«La red va lenta» y «no funciona» son las dos quejas más comunes, y las dos se resuelven igual: con medidas, no con impresiones. Hay dos medidas básicas: la **latencia** (cuánto tarda un paquete en ir y volver, lo que mide `ping`) y el **caudal** (cuántos datos por segundo pasan de verdad, lo que mide `iperf3`). Y cuando algo no funciona, se busca la avería capa por capa: primero el cable, después la dirección, después la ruta, y así hacia arriba.

## Antes de empezar

Partes de las dos sedes del ejercicio 13. Si vienes de él, no hace falta nada; si no, reconstrúyelas:

```console
$ bash scripts/escenario.sh 13
$ bash exercises/14-diagnostico/check.sh --pre
```

## Pasos

### Paso 1 — La línea base

Antes de medir, mira la MTU de `pc1`:

```console
$ podman exec rl-pc1 ip link show eth0
2: eth0@if323: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 65520 qdisc noqueue state UP mode DEFAULT group default qlen 1000
    link/ether fa:34:55:26:7c:ab brd ff:ff:ff:ff:ff:ff link-netnsid 0
```

65520 bytes: las redes de Podman usan paquetes enormes, porque entre contenedores todo pasa por la memoria. Un cable Ethernet usa 1500 (ejercicio 05). Si mides con 65520, cada paquete lleva 43 veces más datos que en una red real, y las medidas no se parecen a nada que vayas a ver fuera. Pon los dos extremos en 1500:

```console
$ podman exec rl-pc1 ip link set eth0 mtu 1500
$ podman exec rl-pc4 ip link set eth0 mtu 1500
```

Arranca una web en `srv` (la usarás en las averías) y el servidor de `iperf3` en `pc4` (`-D`: en segundo plano):

```console
$ podman exec rl-srv sh -c 'mkdir -p /www && echo "Hola desde srv" > /www/index.html && httpd -p 80 -h /www'
$ podman exec rl-pc4 iperf3 -s -D
```

La latencia y el caudal entre las sedes, tal como están ahora:

```console
$ podman exec rl-pc1 ping -c3 -q 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.

--- 10.20.1.10 ping statistics ---
3 packets transmitted, 3 received, 0% packet loss, time 2063ms
rtt min/avg/max/mdev = 0.097/0.105/0.121/0.011 ms
$ podman exec rl-pc1 iperf3 -c 10.20.1.10 -t 5
Connecting to host 10.20.1.10, port 5201
[  5] local 10.10.1.10 port 38732 connected to 10.20.1.10 port 5201
[ ID] Interval           Transfer     Bitrate         Retr  Cwnd
[  5]   0.00-1.00   sec  6.95 GBytes  59.6 Gbits/sec    0    802 KBytes       
[  5]   1.00-2.00   sec  7.09 GBytes  60.9 Gbits/sec    0    988 KBytes       
[  5]   2.00-3.00   sec  5.23 GBytes  45.0 Gbits/sec    0   1.22 MBytes       
[  5]   3.00-4.00   sec  5.47 GBytes  47.0 Gbits/sec  479   1.28 MBytes       
[  5]   4.00-5.00   sec  2.44 GBytes  21.0 Gbits/sec    0   1.28 MBytes       
- - - - - - - - - - - - - - - - - - - - - - - - -
[ ID] Interval           Transfer     Bitrate         Retr
[  5]   0.00-5.00   sec  35.9 GBytes  61.6 Gbits/sec  479            sender
[  5]   0.00-5.00   sec  35.9 GBytes  61.6 Gbits/sec                  receiver

iperf Done.
```

Una décima de milisegundo y unos 60 Gbit/s (los tuyos dependerán de tu procesador): ningún enlace real entre dos sedes es así. Las columnas de `iperf3`:

| Columna | Qué es |
|---|---|
| `Bitrate` | El caudal en ese segundo. La línea `receiver` del final es la que cuenta: lo que llegó de verdad |
| `Retr` | Segmentos que TCP tuvo que volver a enviar porque se perdieron |
| `Cwnd` | La **ventana de congestión**: cuántos datos se atreve TCP a tener en vuelo sin confirmar. Crece mientras todo va bien y se encoge cuando algo se pierde |

### Paso 2 — Una WAN de verdad

`tc` (*traffic control*) decide cómo salen los paquetes por una interfaz. Su módulo **netem** (*network emulator*) imita una red mala: retardo, límite de ancho de banda, pérdida… Ponle a `enlace1`, en los dos routers, 20 ms de retardo y 50 Mbit/s, como una línea contratada entre dos oficinas de la misma ciudad:

```console
$ podman exec rl-router tc qdisc add dev enlace1 root netem delay 20ms rate 50mbit
$ podman exec rl-router2 tc qdisc add dev enlace1 root netem delay 20ms rate 50mbit
$ podman exec rl-router tc qdisc show dev enlace1
qdisc netem 8005: root refcnt 25 limit 1000 delay 20ms rate 50Mbit seed 16220509203810365816
```

Cada router retrasa lo que **sale** por su `enlace1`: 20 ms a la ida y 20 a la vuelta.

```console
$ podman exec rl-pc1 ping -c3 -q 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.

--- 10.20.1.10 ping statistics ---
3 packets transmitted, 3 received, 0% packet loss, time 2002ms
rtt min/avg/max/mdev = 40.121/40.157/40.217/0.042 ms
$ podman exec rl-pc1 iperf3 -c 10.20.1.10 -t 5
Connecting to host 10.20.1.10, port 5201
[  5] local 10.10.1.10 port 38746 connected to 10.20.1.10 port 5201
[ ID] Interval           Transfer     Bitrate         Retr  Cwnd
[  5]   0.00-1.00   sec  6.88 MBytes  57.6 Mbits/sec    0    570 KBytes       
[  5]   1.00-2.00   sec  6.38 MBytes  53.5 Mbits/sec    0    861 KBytes       
[  5]   2.00-3.00   sec  5.50 MBytes  46.1 Mbits/sec    0   1.13 MBytes       
[  5]   3.00-4.00   sec  6.75 MBytes  56.6 Mbits/sec    0   1.41 MBytes       
[  5]   4.00-5.00   sec  5.50 MBytes  46.1 Mbits/sec    0   1.70 MBytes       
- - - - - - - - - - - - - - - - - - - - - - - - -
[ ID] Interval           Transfer     Bitrate         Retr
[  5]   0.00-5.00   sec  31.0 MBytes  52.0 Mbits/sec    0            sender
[  5]   0.00-5.30   sec  29.1 MBytes  46.1 Mbits/sec                  receiver

iperf Done.
```

40 ms de ida y vuelta, y unos 46 Mbit/s: casi los 50 contratados (el resto son cabeceras). Sin pérdida, TCP llena la línea aunque esté lejos.

### Paso 3 — Un poco de pérdida

Ahora el enlace pierde un 2 % de lo que sale de `router`, como un cable en mal estado o una antena con interferencias:

```console
$ podman exec rl-router tc qdisc change dev enlace1 root netem delay 20ms rate 50mbit loss 2%
$ podman exec rl-pc1 ping -c50 -i0.2 -q 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.

--- 10.20.1.10 ping statistics ---
50 packets transmitted, 50 received, 0% packet loss, time 9826ms
rtt min/avg/max/mdev = 40.175/40.335/40.498/0.063 ms
```

`ping` dice que todo va bien. Con un 2 % de pérdida al azar, en 50 pings lo normal es perder uno, y a veces ninguno: un ping corto no es una prueba de que la red esté sana. Mira lo que nota TCP:

```console
$ podman exec rl-pc1 iperf3 -c 10.20.1.10 -t 5
Connecting to host 10.20.1.10, port 5201
[  5] local 10.10.1.10 port 52994 connected to 10.20.1.10 port 5201
[ ID] Interval           Transfer     Bitrate         Retr  Cwnd
[  5]   0.00-1.00   sec   640 KBytes  5.24 Mbits/sec   10   14.1 KBytes       
[  5]   1.00-2.00   sec   384 KBytes  3.15 Mbits/sec    3   14.1 KBytes       
[  5]   2.00-3.00   sec   256 KBytes  2.10 Mbits/sec    5   11.3 KBytes       
[  5]   3.00-4.00   sec   128 KBytes  1.05 Mbits/sec    5   12.7 KBytes       
[  5]   4.00-5.00   sec   384 KBytes  3.14 Mbits/sec    7   11.3 KBytes       
- - - - - - - - - - - - - - - - - - - - - - - - -
[ ID] Interval           Transfer     Bitrate         Retr
[  5]   0.00-5.00   sec  1.75 MBytes  2.94 Mbits/sec   30            sender
[  5]   0.00-5.04   sec  1.50 MBytes  2.50 Mbits/sec                  receiver

iperf Done.
```

De 46 a **2,5 Mbit/s**, con solo un 2 % de pérdida. TCP interpreta cada paquete perdido como una señal de que la red está saturada, y frena: la `Cwnd` cae de más de 1 MB a unos 12 KB, unos pocos paquetes en vuelo. Y como cada vuelta tarda 40 ms, recuperarse es lento. Cuanto más lejos está el otro extremo, más daño hace la misma pérdida.

UDP no frena, porque no se entera de lo que se pierde:

```console
$ podman exec rl-pc1 iperf3 -c 10.20.1.10 -u -b 20M -t 5
Connecting to host 10.20.1.10, port 5201
[  5] local 10.10.1.10 port 45578 connected to 10.20.1.10 port 5201
[ ID] Interval           Transfer     Bitrate         Total Datagrams
[  5]   0.00-1.00   sec  2.38 MBytes  20.0 Mbits/sec  1727  
[  5]   1.00-2.00   sec  2.38 MBytes  20.0 Mbits/sec  1728  
[  5]   2.00-3.00   sec  2.38 MBytes  20.0 Mbits/sec  1725  
[  5]   3.00-4.00   sec  2.39 MBytes  20.0 Mbits/sec  1728  
[  5]   4.00-5.00   sec  2.38 MBytes  20.0 Mbits/sec  1727  
- - - - - - - - - - - - - - - - - - - - - - - - -
[ ID] Interval           Transfer     Bitrate         Jitter    Lost/Total Datagrams
[  5]   0.00-5.00   sec  11.9 MBytes  20.0 Mbits/sec  0.000 ms  0/8635 (0%)  sender
[  5]   0.00-5.04   sec  11.7 MBytes  19.5 Mbits/sec  0.002 ms  153/8635 (1.8%)  receiver

iperf Done.
```

Envió sus 20 Mbit/s y perdió el 1,8 % por el camino. Para una llamada o un vídeo en directo eso es mejor que esperar (un trozo de voz que llega tarde no sirve), y por eso usan UDP. `iperf3 -u` es además la forma más directa de **medir** la pérdida: 8635 datagramas son una muestra mucho mejor que 50 pings. Las cuentas del propio `netem`:

```console
$ podman exec rl-router tc -s qdisc show dev enlace1
qdisc netem 8005: root refcnt 25 limit 1000 delay 20ms loss 2% rate 50Mbit seed 16220509203810365816
 Sent 48390696 bytes 32227 pkt (dropped 172, overlimits 0 requeues 0) 
 backlog 0b 0p requeues 0
```

### Paso 4 — El enlace vuelve a la normalidad

```console
$ podman exec rl-router tc qdisc del dev enlace1 root
$ podman exec rl-router2 tc qdisc del dev enlace1 root
$ podman exec rl-pc1 ping -c3 -q 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.

--- 10.20.1.10 ping statistics ---
3 packets transmitted, 3 received, 0% packet loss, time 2064ms
rtt min/avg/max/mdev = 0.092/0.101/0.110/0.007 ms
```

### Paso 5 — El método: de abajo arriba

Cuando algo no funciona, la tentación es tocar lo primero que se te ocurre. Es más rápido seguir siempre el mismo orden, del cable al servicio. Cada capa depende de la de abajo: si la interfaz está caída, no tiene sentido mirar el firewall.

| # | Pregunta | Cómo se mira |
|---|---|---|
| 1 | ¿Está la interfaz levantada? | `ip -br link` (`UP` / `DOWN`) |
| 2 | ¿Tiene la dirección y la máscara correctas? | `ip -br addr` |
| 3 | ¿Llega a su puerta de enlace? | `ping` al router de su red |
| 4 | ¿Tiene ruta hacia el destino? | `ip route` en el equipo y en cada router del camino |
| 5 | ¿Por dónde se pierde? | `traceroute`, y en los routers `sysctl net.ipv4.ip_forward` y las rutas |
| 6 | ¿Llega al puerto? | `curl`, `nc -zv IP PUERTO`. Si el ping va y el puerto no, busca un firewall (`nft list ruleset`) |
| 7 | ¿Contesta el servicio? | En el servidor: `ss -ltn`, sus registros |

`averia.sh` rompe la red de cinco formas. Solo te dice el síntoma, como te lo contaría un compañero. Haz la primera conmigo:

```console
$ bash exercises/14-diagnostico/averia.sh 1
🔧 Avería 1 lista. Síntoma: «desde pc4 no llego a nada, ni a mi propio router».
```

Capa 3 de la tabla: ¿llega a su puerta de enlace?

```console
$ podman exec rl-pc4 ping -c1 -W2 10.20.1.254
ping: connect: Network unreachable
```

*Network unreachable* sin enviar nada: `pc4` no tiene ninguna ruta para esa dirección, ni siquiera la de su propia red. Baja a la capa 1:

```console
$ podman exec rl-pc4 ip -br link
lo               UNKNOWN        00:00:00:00:00:00 <LOOPBACK,UP,LOWER_UP> 
eth0@if339       DOWN           42:28:ad:91:90:f3 <BROADCAST,MULTICAST> 
```

`eth0` está `DOWN`. Levántala y vuelve a probar:

```console
$ podman exec rl-pc4 ip link set eth0 up
$ podman exec rl-pc4 ping -c1 -W2 10.20.1.254
PING 10.20.1.254 (10.20.1.254) 56(84) bytes of data.
64 bytes from 10.20.1.254: icmp_seq=1 ttl=64 time=0.103 ms

--- 10.20.1.254 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.103/0.103/0.103/0.000 ms
$ podman exec rl-pc4 curl -sS --max-time 3 http://10.10.2.10/
curl: (7) Failed to connect to 10.10.2.10 port 80 after 0 ms: Could not connect to server
```

Ya llega a su router, pero no más allá. No des la avería por resuelta: sigue subiendo por la tabla. Capa 4, las rutas:

```console
$ podman exec rl-pc4 ip route
10.20.1.0/24 dev eth0 proto kernel scope link src 10.20.1.10 
```

Falta la ruta por defecto. Al bajar la interfaz, el kernel borra todas las rutas que salían por ella, y al subirla solo vuelve la de su red. Una avería puede esconder otra:

```console
$ podman exec rl-pc4 ip route add default via 10.20.1.254
$ podman exec rl-pc4 curl -sS --max-time 3 http://10.10.2.10/
Hola desde srv
```

### Paso 6 — Las otras cuatro

Ahora tú. Lanza cada avería, encuéntrala siguiendo la tabla, arréglala y comprueba que `pc4` vuelve a abrir la web de `srv` (y, en la 5, que `pc1` llega a `pc4`) antes de pasar a la siguiente:

```text
bash exercises/14-diagnostico/averia.sh 2
bash exercises/14-diagnostico/averia.sh 3
bash exercises/14-diagnostico/averia.sh 4
bash exercises/14-diagnostico/averia.sh 5
```

No leas `averia.sh` antes de tiempo: ahí está la respuesta.

<details>
<summary>Pistas</summary>

- **2.** El router contesta. ¿Qué le falta a `pc4` para ir más allá de su red?
- **3.** `traceroute` desde `pc4`: ¿llega a aparecer siquiera el primer salto? ¿Qué necesita un Linux para hacer de router (ejercicio 04)?
- **4.** El ping va y la web no: busca algo que filtre por puerto. ¿Pasa lo mismo desde `pc1`?
- **5.** El router de la oficina contesta *Net Unreachable*: le falta una ruta. ¿Quién debería habérsela enseñado? Mira la configuración de OSPF de `router2` con `vtysh -c 'show running-config'`.

</details>

> 🛡️ **En seguridad:** el diagnóstico de red es también la primera herramienta para investigar un incidente. Un caudal que cae de golpe, retransmisiones sin pérdida aparente o una ruta que cambia sola (avería 5) pueden ser un fallo o pueden ser un ataque: un equipo que satura un enlace, o alguien que anuncia rutas falsas. La diferencia la marcan las medidas que tenías de antes. Por eso conviene guardar la **línea base** de cada enlace (latencia, caudal y pérdida en condiciones normales): sin ella no sabes qué es «raro».

## Verifica

Deja la red sin `netem`, con MTU 1500 en `pc1` y `pc4`, y con las cinco averías practicadas y arregladas:

```console
$ bash exercises/14-diagnostico/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Con el enlace del paso 2 (20 ms, 50 Mbit/s, sin pérdida), mide el caudal de **vuelta**, de `pc4` a `pc1`, sin cambiar de servidor.
2. ⭐⭐ Repite el paso 3 con 100 ms de retardo en cada sentido en vez de 20, con la misma pérdida del 2 %. ¿Cuánto cae el caudal ahora? ¿Por qué la distancia empeora el efecto de la pérdida?
3. ⭐⭐⭐ Pon un 2 % de pérdida **solo en `enlace1`** y deja `enlace2` limpio. OSPF no lo ve (los saludos casi siempre llegan): haz que el tráfico entre sedes vaya por `enlace2` sin quitar `netem`, y comprueba con `iperf3` que el caudal se recupera. Después, déjalo todo como estaba.

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ bash scripts/cleanup.sh -y
```

`bash scripts/escenario.sh 13` reconstruye las dos sedes, sin las MTU, la web ni el `iperf3` de este ejercicio.

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `iperf3 -s -D` · `iperf3 -c IP -t 5` | Servidor y cliente: medir el caudal TCP |
| `iperf3 -c IP -R` | Medir en sentido contrario (el servidor envía) |
| `iperf3 -c IP -u -b 20M` | Medir con UDP a un ritmo fijo: pérdida y *jitter* |
| `ping -c50 -i0.2 -q IP` | Latencia y pérdida, solo el resumen |
| `tc qdisc add dev IF root netem delay 20ms rate 50mbit loss 2%` | Imitar una WAN: retardo, límite y pérdida |
| `tc qdisc change …` · `tc qdisc del dev IF root` | Cambiar o quitar `netem` |
| `tc -s qdisc show dev IF` | Las cuentas de la cola: enviados y descartados |
| `ip -br link` · `ip -br addr` · `ip route` | Capa por capa: interfaz, dirección, ruta |
| `nc -zv IP PUERTO` | ¿Llega al puerto? |
