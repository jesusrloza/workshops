# 01 · Reconocimiento: qué ve un atacante

> **Objetivo:** mirar la oficina de Redes Linux con los ojos de quien quiere entrar. Desde fuera y desde dentro descubrirás qué equipos hay, qué puertos tienen abiertos y qué cuentan sus servicios, y verás cómo queda un escaneo en el equipo escaneado. Todo lo que encuentres va a una lista de hallazgos, que es lo que el resto del taller irá cerrando.

![Lo que ve un atacante: desde internet, una IP con el puerto 80; con una ruta, el router le deja llegar a toda la oficina; desde la LAN, todos los servicios de srv, también el eco del 5000/udp](../../docs/assets/diagrams/reconocimiento.svg)

> ⚖️ **Solo contra tu laboratorio.** Escanear equipos ajenos sin permiso por escrito puede ser delito, aunque "solo mires". Aquí el objetivo son tus contenedores `rl-*` (ver [Conceptos](../../docs/md/00-conceptos.md#ética-y-ley)).

Partes de la oficina tal como quedó al final del ejercicio 10 de Redes Linux, con un equipo nuevo en la internet simulada: `atacante` (`198.51.100.66`).

## Antes de empezar

```console
$ bash exercises/01-reconocimiento/check.sh --pre
```

Necesitas la imagen de Redes Linux (`localhost/rl-net:1`): este taller la amplía con las herramientas de seguridad.

## Pasos

### Paso 1 — Prepara el laboratorio

La imagen de este taller parte de `rl-net` y le añade `nmap`, OpenSSH, WireGuard, strongSwan, Squid, nginx, Suricata y Scapy. Se construye una sola vez (tarda unos minutos y ocupa unos 400 MB):

```console
$ podman build -t localhost/rl-sec:1 rl-sec/
STEP 1/2: FROM localhost/rl-net:1
STEP 2/2: RUN apk add --no-cache       nmap nmap-scripts nmap-ncat …
…
COMMIT localhost/rl-sec:1
--> cba3479774d7
Successfully tagged localhost/rl-sec:1
cba3479774d7464044ea6a1161eb236df9868008f3b9369d39766f358594f279
$ podman image ls localhost/rl-sec
REPOSITORY        TAG         IMAGE ID      CREATED        SIZE
localhost/rl-sec  1           cba3479774d7  7 minutes ago  403 MB
```

Ahora monta la oficina con esa imagen. `escenario.sh oficina` borra lo que haya de Redes Linux y la reconstruye entera (router con NAT, DHCP y DNS; `srv` con web, HTTPS y DNS; `web` en internet) más el atacante:

```console
$ bash scripts/escenario.sh oficina
✔ escenario oficina listo
EQUIPO     INTERFAZ   ESTADO IPv4
atacante   eth0       UP     198.51.100.66/24
pc1        eth0       UP     10.10.1.10/24
           ↳ ruta por defecto → 10.10.1.254
pc2        eth0       UP     10.10.1.20/24
pc3        eth0       UP     10.10.1.136/24
           ↳ ruta por defecto → 10.10.1.254
router     dmz        UP     10.10.2.254/24
           lan        UP     10.10.1.254/24
           wan        UP     198.51.100.2/24
           ↳ reenvía (ip_forward=1)
srv        eth0       UP     10.10.2.10/24
           ↳ ruta por defecto → 10.10.2.254
web        eth0       UP     198.51.100.80/24

RED        EQUIPOS
rl-dmz     router srv
rl-isp     atacante router web
rl-lan     pc1 pc2 pc3 router
```

`pc3` toma su IP por DHCP, así que la tuya puede ser otra del rango `.100`–`.150`. Úsala donde en la guía ponga `10.10.1.136` (en alguna salida verás otra: cada una es de una ejecución real).

### Paso 2 — Desde internet: la oficina es una sola IP

Entra en el atacante. Lo primero es saber quién hay: `nmap -sn` descubre equipos sin escanear puertos (`-n`: sin resolver nombres, que aquí no hay DNS y solo daría avisos).

```console
$ podman exec -it rl-atacante sh
atacante:/# nmap -n -sn 198.51.100.0/24
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-08 21:21 +0000
Nmap scan report for 198.51.100.2
Host is up (0.000011s latency).
MAC Address: 62:EB:EB:33:61:03 (Unknown)
Nmap scan report for 198.51.100.80
Host is up (0.000034s latency).
MAC Address: CA:94:40:83:42:D9 (Unknown)
Nmap scan report for 198.51.100.66
Host is up.
Nmap done: 256 IP addresses (3 hosts up) scanned in 1.88 seconds
```

```anatomia
nmap -n -sn 198.51.100.0/24
nmap → el escáner de red
-n → no resuelve nombres (sin DNS en el laboratorio, solo daría avisos)
-sn → solo descubre qué equipos responden; no escanea puertos
198.51.100.0/24 → el rango a recorrer: las 256 direcciones de la «internet» simulada
```

Tres equipos: el router de la oficina (`.2`), `web` (`.80`) y tú mismo (`.66`, sin MAC porque es tu propia tarjeta). Ahora los puertos de la oficina. Sin más opciones, `nmap` prueba los 1000 puertos TCP más usados con un **escaneo SYN** (lo verás por dentro en el paso 6):

```console
atacante:/# nmap -n 198.51.100.2
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-08 21:21 +0000
Nmap scan report for 198.51.100.2
Host is up (0.0000030s latency).
Not shown: 999 closed tcp ports (reset)
PORT   STATE SERVICE
80/tcp open  http
MAC Address: 62:EB:EB:33:61:03 (Unknown)

Nmap done: 1 IP address (1 host up) scanned in 0.13 seconds
atacante:/# nmap -n -sU -p 53,67,123 198.51.100.2
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-08 21:21 +0000
Nmap scan report for 198.51.100.2
Host is up (0.000026s latency).

PORT    STATE  SERVICE
53/udp  closed domain
67/udp  closed dhcps
123/udp closed ntp
MAC Address: 62:EB:EB:33:61:03 (Unknown)

Nmap done: 1 IP address (1 host up) scanned in 0.19 seconds
```

Desde fuera, la oficina es **una IP con un puerto abierto**: el 80 que el router publica con DNAT (Redes Linux, 07). El DNS y el DHCP del router no se ven, porque solo escuchan en la `lan`. Fíjate en los estados de `nmap`:

| Estado | Qué recibió `nmap` | Qué significa |
|---|---|---|
| `open` | SYN/ACK (TCP) o una respuesta (UDP) | Hay un servicio escuchando |
| `closed` | RST (TCP) o ICMP *port unreachable* (UDP) | El equipo existe, pero ahí no escucha nadie |
| `filtered` | Nada, o un ICMP de prohibido | Algo (un firewall) se come las sondas. Lo verás en el 02 |

Que todo lo demás conteste `closed` ya es información: hay un equipo vivo y nada lo protege.

### Paso 3 — Más allá del NAT

En el paso 7 del ejercicio 07 de Redes Linux viste que **NAT no es un firewall**: si un vecino de la `wan` manda paquetes a `10.10.x.x` a través del router, el router los reenvía. Pruébalo como atacante, con una ruta hacia la oficina:

```console
atacante:/# ip route add 10.10.0.0/16 via 198.51.100.2
atacante:/# nmap -n -sn 10.10.1.0/24 | tail -1
Nmap done: 256 IP addresses (256 hosts up) scanned in 2.67 seconds
```

¿256 equipos en una LAN donde hay cuatro? Pregúntale a `nmap` por qué cree que uno cualquiera está vivo:

```console
atacante:/# nmap -n -sn --reason 10.10.1.77
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-08 21:21 +0000
Nmap scan report for 10.10.1.77
Host is up, received reset ttl 63 (0.000029s latency).
Nmap done: 1 IP address (1 host up) scanned in 0.06 seconds
atacante:/# nmap -n -p 80 10.10.1.77
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-08 21:21 +0000
Nmap scan report for 10.10.1.77
Host is up (0.000039s latency).

PORT   STATE SERVICE
80/tcp open  http

Nmap done: 1 IP address (1 host up) scanned in 0.09 seconds
atacante:/# curl -s http://10.10.1.77/
Hola desde srv
```

`10.10.1.77` no existe, pero contesta en el puerto 80... con la web de `srv`. Para decidir si un equipo está vivo, `nmap -sn` envía un ping, un SYN al 443 y un **ACK al 80**, y le basta con cualquier respuesta: aquí, un RST. Mira la regla del DNAT del router:

```console
atacante:/# exit
$ podman exec rl-router nft list chain ip nat prerouting
table ip nat {
	chain prerouting {
		type nat hook prerouting priority dstnat; policy accept;
		iifname "wan" tcp dport 80 dnat to 10.10.2.10
	}
}
```

```anatomia
podman exec rl-router nft list chain ip nat prerouting
podman exec rl-router → corre el comando dentro del contenedor `rl-router`
nft list chain → muestra las reglas de una sola cadena (no todo el conjunto de reglas)
ip → la **familia** de la tabla: solo IPv4
nat → el nombre de la **tabla**
prerouting → la **cadena**: se evalúa al llegar el paquete, antes de decidir su ruta
```

La regla dice "todo lo que entre por la `wan` hacia el puerto 80", **sin mirar el destino**. Cualquier IP a la que apunte el atacante, en el puerto 80, acaba en `srv`. Es un error real y frecuente: la regla que se escribió para publicar una web también publica todo un rango. Para descubrir equipos sin que el DNAT engañe a `nmap`, usa solo el ping (`-PE`):

```console
$ podman exec -it rl-atacante sh
atacante:/# nmap -n -sn -PE 10.10.1.0/24 10.10.2.0/24
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-08 21:21 +0000
Nmap scan report for 10.10.1.10
Host is up (0.000029s latency).
Nmap scan report for 10.10.1.136
Host is up (0.000025s latency).
Nmap scan report for 10.10.1.254
Host is up (0.000022s latency).
Nmap scan report for 10.10.2.10
Host is up (0.000018s latency).
Nmap scan report for 10.10.2.254
Host is up (0.000014s latency).
Nmap done: 512 IP addresses (5 hosts up) scanned in 3.89 seconds
atacante:/# ip route del 10.10.0.0/16 via 198.51.100.2
atacante:/# exit
```

Desde internet se llega a la LAN y a la DMZ. Solo falta `pc2`, y no porque esté protegido: no tiene ruta por defecto (Redes Linux, 04) y su respuesta no sabe volver. Eso es suerte, no seguridad. Al terminar has quitado la ruta: el check lo comprueba.

### Paso 4 — Desde dentro: lo que ve un equipo de la LAN

Muchos ataques empiezan dentro: un portátil con malware, una persona con un cable o un equipo ya comprometido. Haz de `pc3`. En su propia red, `nmap -sn` pregunta por ARP, que ningún equipo puede ignorar si quiere hablar con los demás:

```console
$ podman exec -it rl-pc3 sh
pc3:/# nmap -n -sn 10.10.1.0/24
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-08 21:21 +0000
Nmap scan report for 10.10.1.10
Host is up (0.000021s latency).
MAC Address: 32:F5:CA:AD:85:22 (Unknown)
Nmap scan report for 10.10.1.20
Host is up (0.000033s latency).
MAC Address: C6:73:98:49:72:0D (Unknown)
Nmap scan report for 10.10.1.254
Host is up (0.000028s latency).
MAC Address: 3A:FA:E7:2C:E6:E4 (Unknown)
Nmap scan report for 10.10.1.136
Host is up.
Nmap done: 256 IP addresses (4 hosts up) scanned in 1.88 seconds
```

Ahora `pc2` sí aparece: ARP no necesita rutas. El servidor de la DMZ, con los 65535 puertos TCP (`-p-`). Con `-oN` guardas el resultado en un archivo, que es lo que harías en una auditoría para el informe:

```console
pc3:/# nmap -n -p- 10.10.2.10 -oN /root/srv.nmap
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-08 21:21 +0000
Nmap scan report for 10.10.2.10
Host is up (0.0000040s latency).
Not shown: 65532 closed tcp ports (reset)
PORT    STATE SERVICE
53/tcp  open  domain
80/tcp  open  http
443/tcp open  https

Nmap done: 1 IP address (1 host up) scanned in 0.56 seconds
```

En una red local real, `-p-` tarda minutos; aquí, medio segundo. UDP es más difícil de escanear (un puerto abierto puede no contestar nada), así que se prueban los puertos que interesan:

```console
pc3:/# nmap -n -sU -p 53,67,123,161,5000 10.10.2.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-08 21:21 +0000
Nmap scan report for 10.10.2.10
Host is up (0.00023s latency).

PORT     STATE  SERVICE
53/udp   open   domain
67/udp   closed dhcps
123/udp  closed ntp
161/udp  closed snmp
5000/udp open   upnp

Nmap done: 1 IP address (1 host up) scanned in 0.17 seconds
```

El 53 es el DNS de `oficina.lab`. Pero ¿y el **5000/udp**? `nmap` lo llama `upnp` solo porque ese es el servicio habitual de ese número: no lo ha comprobado. Háblale:

```console
pc3:/# echo hola | nc -u -w1 10.10.2.10 5000
hola
```

Devuelve lo que le mandas: es el servicio de eco que montaste en el ejercicio 06 de Redes Linux para practicar UDP y que nadie quitó. Es el hallazgo típico de una auditoría: **un servicio que nadie recuerda**. No hace daño a propósito, pero responde a cualquiera, y un servicio olvidado tampoco se actualiza.

### Paso 5 — Lo que cuentan los servicios

Saber que un puerto está abierto es la mitad. La otra mitad es saber qué programa hay detrás y qué versión tiene, para buscar sus fallos conocidos. `-sV` se lo pregunta al servicio:

```console
pc3:/# nmap -n -sV -p 53 10.10.2.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-08 21:21 +0000
Nmap scan report for 10.10.2.10
Host is up (0.000050s latency).

PORT   STATE SERVICE VERSION
53/tcp open  domain  dnsmasq 2.91

Service detection performed. Please report any incorrect results at https://nmap.org/submit/ .
Nmap done: 1 IP address (1 host up) scanned in 6.25 seconds
```

> En los puertos 80 y 443, `-sV` tarda más de un minuto y no reconoce el servidor web de busybox: no te hace falta probarlo.

Los certificados también hablan. Los scripts de `nmap` (NSE) hacen preguntas concretas; `ssl-cert` lee el certificado del 443:

```console
pc3:/# nmap -n -p 443 --script ssl-cert 10.10.2.10 | grep -E 'Subject|Issuer|Not valid'
| ssl-cert: Subject: commonName=www.oficina.lab
| Subject Alternative Name: DNS:www.oficina.lab, DNS:srv.oficina.lab
| Issuer: commonName=www.oficina.lab
| Not valid before: 2026-12-08T21:17:33
| Not valid after:  2027-01-07T21:17:33
pc3:/# exit
```

El certificado le da al atacante los **nombres internos** (`srv.oficina.lab`) y le dice que es autofirmado (el emisor es él mismo), así que los usuarios están acostumbrados a aceptar el aviso del navegador. Lo arreglarás con una CA propia en el módulo 07.

### Paso 6 — El escaneo visto desde el otro lado

Un escaneo deja rastro. Lanza el escaneo desde `pc3` en segundo plano (`-d`), con 2 segundos de retraso, y mientras tanto captura en `srv`. `-c 8` para la captura sola a los 8 paquetes, y `-Pn` le dice a `nmap` que no haga la detección previa (ya sabes que `srv` está vivo), para que solo se vea el escaneo:

```console
$ podman exec -d rl-pc3 sh -c 'sleep 2; nmap -n -Pn -p 22,80,443 10.10.2.10'
1ba0587ced164ccf08f4579e21376ce0fadab0eef92f37912e4a9e859ab83755
$ podman exec rl-srv tcpdump -c 8 -U -ni eth0 -w /tmp/escaneo.pcap tcp
tcpdump: listening on eth0, link-type EN10MB (Ethernet), snapshot length 262144 bytes
8 packets captured
8 packets received by filter
0 packets dropped by kernel
$ podman exec rl-srv tcpdump -nr /tmp/escaneo.pcap
reading from file /tmp/escaneo.pcap, link-type EN10MB (Ethernet), snapshot length 262144
21:38:20.926506 IP 10.10.1.104.54706 > 10.10.2.10.80: Flags [S], seq 1973233681, win 1024, options [mss 1460], length 0
21:38:20.926520 IP 10.10.2.10.80 > 10.10.1.104.54706: Flags [S.], seq 4014491064, ack 1973233682, win 65280, options [mss 1360], length 0
21:38:20.926534 IP 10.10.1.104.54706 > 10.10.2.10.80: Flags [R], seq 1973233682, win 0, length 0
21:38:20.926544 IP 10.10.1.104.54706 > 10.10.2.10.443: Flags [S], seq 1973233681, win 1024, options [mss 1460], length 0
21:38:20.926547 IP 10.10.2.10.443 > 10.10.1.104.54706: Flags [S.], seq 461169174, ack 1973233682, win 65280, options [mss 1360], length 0
21:38:20.926553 IP 10.10.1.104.54706 > 10.10.2.10.443: Flags [R], seq 1973233682, win 0, length 0
21:38:20.926559 IP 10.10.1.104.54706 > 10.10.2.10.22: Flags [S], seq 1973233681, win 1024, options [mss 1460], length 0
21:38:20.926561 IP 10.10.2.10.22 > 10.10.1.104.54706: Flags [R.], seq 0, ack 1973233682, win 0, length 0
```

```anatomia
podman exec rl-srv tcpdump -c 8 -U -ni eth0 -w /tmp/escaneo.pcap tcp
podman exec rl-srv → corre en `rl-srv`, el equipo que recibe el escaneo
tcpdump → captura paquetes de una interfaz
-c 8 → se detiene tras 8 paquetes
-U → escribe cada paquete al archivo en cuanto llega, sin esperar a llenar el búfer
-ni eth0 → `-n` no resuelve nombres y `-i eth0` elige la interfaz
-w /tmp/escaneo.pcap → guarda la captura en un archivo, para leerla después
tcp → filtro: solo paquetes TCP
```

```anatomia
podman exec -d rl-pc3 sh -c 'sleep 2; nmap -n -Pn -p 22,80,443 10.10.2.10'
podman exec -d rl-pc3 → ejecuta en `rl-pc3`; `-d` lo deja en segundo plano y devuelve la terminal
sh -c → una shell que ejecuta el texto entre comillas (hace falta para encadenar dos órdenes con `;`)
'sleep 2; → espera 2 segundos para que la captura de la otra terminal ya esté en marcha
nmap → el escáner de puertos
-n → no resuelve nombres (aquí no hay DNS)
-Pn → no hace detección previa del equipo: va directo a los puertos
-p 22,80,443 → solo esos tres puertos, en vez de los 1000 habituales
10.10.2.10 → el objetivo, `srv`
```

> No pares las capturas con `pkill tcpdump`: en Ubuntu, AppArmor no deja que el contenedor le mande señales (por eso `-c`). Ver [problemas frecuentes](../../docs/md/troubleshooting.md#pkill-tcpdump-no-para-la-captura).

Es el **escaneo SYN** (o *semiabierto*): `nmap` manda el primer paso del saludo (`[S]`). Si el puerto está cerrado, `srv` contesta RST (`[R.]`, el 22). Si está abierto, contesta SYN/ACK (`[S.]`), y `nmap`, en lugar de completar el saludo, corta con un RST (`[R]`). La conexión no llega a abrirse, así que el programa (el servidor web) no se entera, pero la red sí. Hay huellas fáciles de reconocer: el mismo puerto de origen para todo, `win 1024` y muchos puertos distintos en milisegundos. Las buscarás con un IDS en el módulo 11.

### Paso 7 — La lista de hallazgos

Apunta lo que has encontrado:

```console
$ cp exercises/01-reconocimiento/hallazgos.plantilla exercises/01-reconocimiento/hallazgos.txt
$ nano exercises/01-reconocimiento/hallazgos.txt
```

Con eso tienes la superficie de ataque de la oficina. Estos hallazgos son el plan del taller:

| Hallazgo | Dónde se cierra |
|---|---|
| Servicios que responden a cualquiera (como el eco del 5000/udp) | 02 · firewall de host |
| Desde internet se llega a la LAN y a la DMZ (NAT no es un firewall) | 03 · firewall perimetral |
| La regla DNAT publica cualquier destino en el puerto 80 | 04 · publicar servicios |
| Certificado autofirmado que revela los nombres internos | 07 · TLS y PKI |
| Un escaneo pasa sin que nadie se entere | 05 · logs del firewall y 11 · IDS |

## Verifica

```console
$ bash exercises/01-reconocimiento/check.sh
```

Comprueba que la oficina está montada, que el atacante ya no tiene la ruta del paso 3, el escaneo guardado y la captura, y tus hallazgos.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Escanea la LAN desde `srv`. Si un atacante entra en el servidor de la DMZ, ¿hasta dónde llega?
2. ⭐⭐ Repite la captura del paso 6 con un escaneo **connect** (`-sT`, el que usa `nmap` cuando no puede crear paquetes a mano) sobre el puerto 80. ¿Qué paquete aparece que antes no estaba? ¿Quién se entera ahora del escaneo?
3. ⭐⭐ Arregla la regla DNAT del router para que solo traduzca lo que va a su IP pública. Comprueba que desde internet la web sigue publicada, pero que con la ruta del paso 3 `nmap -sn` ya no ve 256 equipos.
4. ⭐⭐⭐ Ponte del lado de la defensa: sin escanear, averigua desde el router qué MAC tiene `pc3` y hasta cuándo le dura la IP.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Lo mismo que hiciste desde `pc3` en el paso 4, pero desde `rl-srv`. ¿Necesita ruta?
- **2.** Fíjate en los `Flags` de la captura: ¿se completa el saludo en tres pasos?
- **3.** A la regla le falta una condición sobre el destino. `nft -a` te da el número (*handle*) de la regla para cambiarla.
- **4.** El router es el servidor DHCP: guarda los préstamos en un archivo. Busca `lease` en `/etc/dhcp.conf`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `podman exec rl-srv nmap -n -sn 10.10.1.0/24 | grep report`
- **2.** `tcpdump -c 6 … tcp port 80` en `srv`, y `nmap -n -Pn -sT -p 80 10.10.2.10` desde `pc3`.
- **3.** `nft replace rule ip nat prerouting handle N iifname wan ip daddr 198.51.100.2 tcp dport 80 dnat to 10.10.2.10`
- **4.** `cat /var/lib/misc/dnsmasq.leases`: el primer número es la caducidad en segundos desde 1970 (`date -d @NÚMERO`).

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Nada que limpiar: el ejercicio 02 parte de esta misma oficina. Si la apagas o reinicias, `bash scripts/escenario.sh 01` la reconstruye.

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `nmap -n -sn RED` | Descubrir equipos vivos (ARP en tu red; ping, SYN 443 y ACK 80 fuera de ella) |
| `nmap -n -sn -PE RED` | Descubrir solo con ping |
| `nmap -n IP` / `-p-` / `-p 22,80` | Puertos TCP: los 1000 habituales, todos o algunos |
| `nmap -n -sU -p LISTA IP` | Puertos UDP |
| `nmap -n -sV -p PUERTO IP` | Programa y versión del servicio |
| `nmap --script ssl-cert -p 443 IP` | Leer el certificado TLS |
| `--reason` / `-Pn` / `-oN archivo` | Por qué decide el estado / sin detección previa / guardar el resultado |
| `tcpdump -c N -U -w archivo` | Capturar N paquetes en segundo plano |
