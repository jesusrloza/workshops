# 06 · TCP y UDP: puertos, conexiones y el saludo

> **Objetivo:** montar dos servicios en el servidor de la DMZ, uno TCP (una web) y otro UDP (un eco), y ver qué hay por debajo: qué puertos escuchan, cómo se abre y se cierra una conexión TCP, qué diferencia hay con UDP, y cómo distinguir un puerto abierto, uno cerrado y uno filtrado por un firewall. Es justo lo que hace un escáner de puertos.

![TCP: el saludo en tres pasos (SYN, SYN-ACK, ACK), los datos y el cierre con FIN; un puerto cerrado contesta RST y uno filtrado no contesta nada](../../docs/assets/diagrams/tcp.svg)

Sigues con la oficina del 05: `pc1` en la LAN, `srv` en la DMZ y el router entre los dos.

## Antes de empezar

```console
$ bash exercises/06-tcp-udp/check.sh --pre
```

Si apagaste los equipos o reiniciaste, la pista te dirá cómo reconstruir la oficina con `bash scripts/escenario.sh 05`.

## Pasos

### Paso 1 — Dos servicios en `srv`

Una web con el servidor `httpd` de busybox, que sirve los archivos de una carpeta, y un servicio de eco por UDP con `socat`, que devuelve lo que recibe:

```console
$ podman exec rl-srv sh -c 'mkdir -p /www && echo "Hola desde srv" > /www/index.html'
$ podman exec rl-srv httpd -p 80 -h /www
$ podman exec -d rl-srv socat udp-listen:5000,fork exec:cat
```

```anatomia
socat udp-listen:5000,fork exec:cat
socat                        → conecta dos "extremos" y pasa los datos de uno a otro
udp-listen:5000              → primer extremo: escucha en el puerto UDP 5000
fork                         → atiende a cada cliente en un proceso nuevo (y sigue escuchando)
exec:cat                     → segundo extremo: el programa cat, que devuelve lo que recibe
```

`httpd` se queda en segundo plano él solo. A `socat` hay que lanzarlo con `podman exec -d`.

### Paso 2 — ¿Qué escucha el servidor?

```console
$ podman exec rl-srv ss -tuln
Netid State  Recv-Q Send-Q Local Address:Port Peer Address:Port
udp   UNCONN 0      0            0.0.0.0:5000      0.0.0.0:*
tcp   LISTEN 0      9                  *:80              *:*
$ podman exec rl-srv ss -tulnp
Netid State  Recv-Q Send-Q Local Address:Port Peer Address:PortProcess
udp   UNCONN 0      0            0.0.0.0:5000      0.0.0.0:*    users:(("socat",pid=17,fd=5))
tcp   LISTEN 0      9                  *:80              *:*    users:(("httpd",pid=16,fd=3))
```

Lo viste en tu máquina en el ejercicio 01. `-t` y `-u` son TCP y UDP, `-l` solo lo que escucha, `-n` números en lugar de nombres y `-p` el programa. El puerto TCP está en estado `LISTEN`: espera conexiones. El UDP sale como `UNCONN` porque en UDP **no hay conexiones**. `*` y `0.0.0.0` significan "en todas las direcciones del equipo".

> 🛡️ **En seguridad:** `ss -tulnp` es lo primero que se ejecuta al auditar un servidor. Cada línea es un servicio expuesto: hay que saber qué es, por qué está ahí y quién debe poder llegar a él.

### Paso 3 — Puerto abierto, puerto cerrado

`nc -z` intenta conectar y cierra en cuanto lo consigue, sin enviar datos:

```console
$ podman exec rl-pc1 nc -zv 10.10.2.10 80
Connection to 10.10.2.10 80 port [tcp/http] succeeded!
$ podman exec rl-pc1 nc -zv 10.10.2.10 81
nc: connect to 10.10.2.10 port 81 (tcp) failed: Connection refused
```

*Connection refused*: el paquete llegó a `srv`, pero nada escucha en el 81 y el sistema lo rechaza al momento. El puerto está **cerrado**, que no es lo mismo que inalcanzable.

### Paso 4 — El *handshake*, en directo

Captura en `srv` el tráfico de los puertos 80 y 81 mientras pides la web con `curl` y lo intentas en el 81:

```console
$ podman exec -d rl-srv tcpdump -U -ni eth0 -c 14 -w /tmp/hs.pcap tcp port 80 or tcp port 81
$ podman exec rl-pc1 curl -s http://10.10.2.10/
Hola desde srv
$ podman exec rl-pc1 curl -sS http://10.10.2.10:81/
curl: (7) Failed to connect to 10.10.2.10 port 81 after 0 ms: Could not connect to server
$ podman exec rl-srv tcpdump -nr /tmp/hs.pcap
reading from file /tmp/hs.pcap, link-type EN10MB (Ethernet), snapshot length 262144
00:37:32.627972 IP 10.10.1.10.58634 > 10.10.2.10.80: Flags [S], seq 2395259377, win 64240, options [mss 1460,sackOK,TS val 3627499434 ecr 0,nop,wscale 10], length 0
00:37:32.627987 IP 10.10.2.10.80 > 10.10.1.10.58634: Flags [S.], seq 903216566, ack 2395259378, win 64704, options [mss 1360,sackOK,TS val 3369614670 ecr 3627499434,nop,wscale 10], length 0
00:37:32.628006 IP 10.10.1.10.58634 > 10.10.2.10.80: Flags [.], ack 1, win 63, options [nop,nop,TS val 3627499434 ecr 3369614670], length 0
00:37:32.628056 IP 10.10.1.10.58634 > 10.10.2.10.80: Flags [P.], seq 1:75, ack 1, win 63, options [nop,nop,TS val 3627499434 ecr 3369614670], length 74: HTTP: GET / HTTP/1.1
00:37:32.628061 IP 10.10.2.10.80 > 10.10.1.10.58634: Flags [.], ack 75, win 64, options [nop,nop,TS val 3369614670 ecr 3627499434], length 0
00:37:32.628289 IP 10.10.2.10.80 > 10.10.1.10.58634: Flags [P.], seq 1:209, ack 75, win 64, options [nop,nop,TS val 3369614670 ecr 3627499434], length 208: HTTP: HTTP/1.1 200 OK
00:37:32.628316 IP 10.10.1.10.58634 > 10.10.2.10.80: Flags [.], ack 209, win 63, options [nop,nop,TS val 3627499434 ecr 3369614670], length 0
00:37:32.628330 IP 10.10.2.10.80 > 10.10.1.10.58634: Flags [P.], seq 209:224, ack 75, win 64, options [nop,nop,TS val 3369614670 ecr 3627499434], length 15: HTTP
00:37:32.628336 IP 10.10.1.10.58634 > 10.10.2.10.80: Flags [.], ack 224, win 63, options [nop,nop,TS val 3627499434 ecr 3369614670], length 0
00:37:32.628342 IP 10.10.2.10.80 > 10.10.1.10.58634: Flags [F.], seq 224, ack 75, win 64, options [nop,nop,TS val 3369614670 ecr 3627499434], length 0
00:37:32.628404 IP 10.10.1.10.58634 > 10.10.2.10.80: Flags [F.], seq 75, ack 225, win 63, options [nop,nop,TS val 3627499434 ecr 3369614670], length 0
00:37:32.628409 IP 10.10.2.10.80 > 10.10.1.10.58634: Flags [.], ack 76, win 64, options [nop,nop,TS val 3369614670 ecr 3627499434], length 0
00:37:32.793505 IP 10.10.1.10.60472 > 10.10.2.10.81: Flags [S], seq 3613302455, win 64240, options [mss 1460,sackOK,TS val 1232958168 ecr 0,nop,wscale 10], length 0
00:37:32.793518 IP 10.10.2.10.81 > 10.10.1.10.60472: Flags [R.], seq 0, ack 3613302456, win 0, length 0
```

Una conexión TCP entera en 12 paquetes. Los `Flags` son la clave (`S` = SYN, `.` = ACK, `P` = PUSH, hay datos; `F` = FIN; `R` = RESET):

| Paquetes | Qué pasa |
|---|---|
| `[S]` → `[S.]` → `[.]` | El ***handshake* de tres pasos**: `pc1` pide conexión (SYN), `srv` acepta (SYN-ACK) y `pc1` confirma (ACK). Cada uno elige un número de secuencia inicial al azar (`seq 2395259377`, `seq 903216566`) |
| `[P.]` `GET /` y `[P.]` `200 OK` | Los datos: la petición y la respuesta. Cada lado confirma lo recibido con `ack` = el siguiente byte que espera (`ack 75`: "recibí hasta el 74") |
| `[F.]` → `[F.]` → `[.]` | El cierre: cada lado dice que ha terminado (FIN) y el otro lo confirma |
| `[S]` → `[R.]` | El intento en el 81: SYN y respuesta inmediata con RESET. Eso es *Connection refused* |

Más detalles que ya conoces:

- `10.10.1.10.58634`: el último número es el **puerto**. El del servidor es el conocido (80); el del cliente lo elige el sistema al azar, uno distinto en cada conexión (un **puerto efímero**).
- `mss 1460` y `mss 1360`: en el SYN, cada lado anuncia el **MSS** (*Maximum Segment Size*: cuántos datos caben en un segmento TCP). Es su MTU menos 40 bytes de cabeceras: 1500 en la LAN y 1400 en la DMZ, las MTU del ejercicio 05. TCP usa el menor de los dos.

### Paso 5 — Estados de una conexión

Mira las conexiones TCP de los dos equipos (`-a`: todas, no solo las que escuchan):

```console
$ podman exec rl-pc1 ss -tan
State     Recv-Q Send-Q Local Address:Port  Peer Address:Port
TIME-WAIT 0      0         10.10.1.10:58632   10.10.2.10:80
$ podman exec rl-srv ss -tan
State     Recv-Q Send-Q       Local Address:Port        Peer Address:Port
LISTEN    0      9                        *:80                     *:*
TIME-WAIT 0      0      [::ffff:10.10.2.10]:80   [::ffff:10.10.1.10]:58634
```

Las dos conexiones de los pasos 3 y 4 ya terminaron, pero quedan en `TIME-WAIT`: **quien cierra primero** espera un minuto antes de olvidar la conexión, por si llega tarde algún paquete. La del `nc -z` (puerto 58632) la cerró `pc1`; la del `curl` (58634), `srv`, que cerró nada más enviar la respuesta. Otros estados que verás: `ESTAB` (establecida), `SYN-SENT` (esperando respuesta al SYN), `CLOSE-WAIT`.

`[::ffff:10.10.2.10]` es una dirección IPv4 escrita en formato IPv6: `httpd` escucha con un socket IPv6 que también acepta IPv4.

### Paso 6 — UDP: sin conexión

```console
$ podman exec -d rl-srv tcpdump -U -ni eth0 -c 4 -w /tmp/udp.pcap udp or icmp
$ podman exec rl-pc1 sh -c 'echo hola | nc -u -w1 10.10.2.10 5000'
hola
$ podman exec rl-pc1 sh -c 'echo hola | nc -u -w1 10.10.2.10 5001'
$ podman exec rl-srv tcpdump -nr /tmp/udp.pcap
reading from file /tmp/udp.pcap, link-type EN10MB (Ethernet), snapshot length 262144
00:37:46.151243 IP 10.10.1.10.50937 > 10.10.2.10.5000: UDP, length 5
00:37:46.153050 IP 10.10.2.10.5000 > 10.10.1.10.50937: UDP, length 5
00:37:47.211053 IP 10.10.1.10.53700 > 10.10.2.10.5001: UDP, length 5
00:37:47.211078 IP 10.10.2.10 > 10.10.1.10: ICMP 10.10.2.10 udp port 5001 unreachable, length 41
```

Con UDP no hay *handshake* ni cierre: un paquete de ida (`hola` y el salto de línea: 5 bytes) y uno de vuelta. Si el puerto está cerrado, no hay RESET (eso es de TCP): `srv` contesta con un ICMP ***port unreachable***. `nc` no te avisa de nada, y ese silencio es el problema de UDP: si se pierde un paquete, nadie lo reenvía. Lo usan los servicios a los que les compensa la rapidez: DNS, DHCP, voz y vídeo, juegos.

### Paso 7 — Cerrado o filtrado

Un firewall que **descarta** paquetes no se parece a un puerto cerrado. Añade al router una regla que descarte lo que va hacia el puerto TCP 8080 (en la cadena `forward`: lo que **atraviesa** el router):

```console
$ podman exec rl-router nft add table ip filtro
$ podman exec rl-router nft add chain ip filtro paso '{ type filter hook forward priority 0; }'
$ podman exec rl-router nft add rule ip filtro paso tcp dport 8080 drop
$ podman exec rl-pc1 nc -zv -w2 10.10.2.10 8080
nc: connect to 10.10.2.10 port 8080 (tcp) timed out: Operation in progress
$ podman exec rl-pc1 nc -zv -w2 10.10.2.10 79-81
nc: connect to 10.10.2.10 port 79 (tcp) failed: Connection refused
Connection to 10.10.2.10 80 port [tcp/http] succeeded!
nc: connect to 10.10.2.10 port 81 (tcp) failed: Connection refused
```

Tres respuestas, tres estados:

| Respuesta | Estado | Qué pasó |
|---|---|---|
| *succeeded* | **Abierto** | Algo escucha y aceptó la conexión |
| *Connection refused* | **Cerrado** | El equipo existe y contestó con un RESET: no hay nada en ese puerto |
| *timed out* | **Filtrado** | Nadie contestó: un firewall se tragó el SYN (o el equipo no existe) |

Es exactamente lo que distingue un escáner de puertos como `nmap`. Quita la regla:

```console
$ podman exec rl-router nft delete table ip filtro
$ podman exec rl-pc1 nc -zv -w2 10.10.2.10 8080
nc: connect to 10.10.2.10 port 8080 (tcp) failed: Connection refused
```

Sin el firewall, el 8080 pasa de filtrado a cerrado.

> 🛡️ **En seguridad:** escanear puertos de equipos que no son tuyos, o sin permiso de quien los administra, puede ser ilegal y casi siempre activa alarmas. En este laboratorio la red es tuya.

## Verifica

Deja la web en el puerto 80 y el eco UDP en el 5000 de `srv`, la captura del paso 4 y el router sin la tabla `filtro`:

```console
$ bash exercises/06-tcp-udp/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Repite el `curl` del paso 4 un par de veces y mira el puerto de origen de `pc1` con `ss -tan`. ¿Cambia? ¿Entre qué valores lo elige el sistema?
2. ⭐⭐ Arranca en `srv` otro `httpd` que escuche **solo** en `127.0.0.1`, puerto 8081. ¿Cómo se ve en `ss`? ¿Llega `pc1`? ¿Y el propio `srv`?
3. ⭐⭐ Vuelve a poner la regla del paso 7, pero en lugar de `drop` usa `reject with tcp reset`. ¿Qué ve ahora `nc`? ¿Puede saber `pc1` que hay un firewall?
4. ⭐⭐⭐ Escribe un escáner en bash, sin `nc`, que diga si cada puerto de una lista está abierto, cerrado o filtrado. Pruébalo con 79, 80, 81 y 8080, con la regla `drop` del paso 7 puesta.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** El rango de puertos efímeros es un ajuste del kernel: `sysctl -a | grep port_range`.
- **2.** `httpd --help`: la opción `-p` acepta `IP:PUERTO`.
- **3.** `reject with tcp reset` responde con un RESET en nombre del servidor.
- **4.** bash puede abrir conexiones TCP redirigiendo a `/dev/tcp/IP/PUERTO`. Ponle un límite de tiempo con `timeout` y mira el código de salida (`$?`).

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `sysctl net.ipv4.ip_local_port_range` → de 32768 a 60999.
- **2.** `podman exec rl-srv httpd -p 127.0.0.1:8081 -h /www`. En `ss -tln` aparece `127.0.0.1:8081` en lugar de `*:80`.
- **3.** `nc` dice *Connection refused*, igual que un puerto cerrado.
- **4.** `timeout 2 bash -c "echo > /dev/tcp/$ip/$p"`: código 0 = abierto, 1 = cerrado (rechazado), otro = filtrado (lo cortó `timeout`).

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza (después del ejercicio 10)

El bloque 2 sigue con esta oficina, y la web de `srv` vuelve a salir en los ejercicios siguientes: no borres nada. `bash scripts/escenario.sh 06` la deja como al final de este ejercicio. Cuando termines el 10:

```console
$ bash scripts/cleanup.sh -y
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `ss -tulnp` | Puertos TCP y UDP en escucha, con su programa |
| `ss -tan` | Todas las conexiones TCP y su estado |
| `nc -zv IP PUERTO[-PUERTO]` | ¿Está abierto? (sin enviar datos) |
| `echo hola \| nc -u -w1 IP PUERTO` | Enviar un datagrama UDP y esperar 1 s la respuesta |
| `curl -s http://IP:PUERTO/` | Pedir una web |
| `httpd -p PUERTO -h DIR` | Servidor web mínimo (busybox) |
| `socat udp-listen:P,fork exec:cat` | Servicio de eco UDP |
| `tcpdump … tcp port 80` | Capturar solo un puerto (`Flags`: S, S., ., P., F., R.) |
| `nft add rule ip filtro paso tcp dport N drop` | Filtrar un puerto en el tráfico que atraviesa el router |
