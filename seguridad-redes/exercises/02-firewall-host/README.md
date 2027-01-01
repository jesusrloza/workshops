# 02 · Firewall de host: solo entra lo que ofreces

> **Objetivo:** proteger `srv` con su propio firewall de `nftables`. Dejarás pasar solo los servicios que ofrece, descartarás todo lo demás (política *drop*), apuntarás lo descartado en un log y comprobarás con `nmap` cómo cambia lo que ve un atacante. Y entenderás por qué un firewall *con estado* necesita una sola regla para todas las respuestas.

![Firewall de host en srv: la cadena entrada acepta las conexiones establecidas, el DNS, la web, el HTTPS y el ping; lo demás se apunta en el log (NFLOG 1) y se descarta](../../docs/assets/diagrams/firewall-host.svg)

Sigues con la oficina del 01. En la lista de hallazgos había un servicio de eco en el 5000/udp que nadie recordaba, y todo lo demás contestaba `closed`: cualquiera podía ver qué hay y qué no. Lo que más protege es lo que menos se ve.

> **Firewall de host o perimetral.** Un firewall de host protege a un equipo, y lo lleva el propio equipo. Uno perimetral (ejercicio 03) protege una red entera desde el router. Se usan los dos: si el perimetral falla, o el ataque viene de dentro de la misma red, el de host sigue ahí. Es la *defensa en profundidad* de los [Conceptos](../../docs/md/00-conceptos.md).

## Antes de empezar

```console
$ bash exercises/02-firewall-host/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 01` reconstruye la oficina.

## Pasos

### Paso 1 — Qué ofrece srv

Antes de escribir reglas, mira desde dentro qué escucha `srv`. `ss -tulnp`: TCP y UDP, solo lo que escucha (`l`), sin resolver nombres (`n`) y con el proceso (`p`):

```console
$ podman exec -it rl-srv sh
srv:/# ss -tulnp
Netid State  Recv-Q Send-Q                    Local Address:Port Peer Address:PortProcess                       
udp   UNCONN 0      0                               0.0.0.0:5000      0.0.0.0:*    users:(("socat",pid=10,fd=5))
udp   UNCONN 0      0                             127.0.0.1:53        0.0.0.0:*                                 
udp   UNCONN 0      0                            10.10.2.10:53        0.0.0.0:*                                 
udp   UNCONN 0      0                                 [::1]:53           [::]:*                                 
udp   UNCONN 0      0      [fe80::8419:a2ff:fe9a:865f]%eth0:53           [::]:*                                 
tcp   LISTEN 0      5                               0.0.0.0:443       0.0.0.0:*    users:(("socat",pid=16,fd=6))
tcp   LISTEN 0      32                            127.0.0.1:53        0.0.0.0:*                                 
tcp   LISTEN 0      32                           10.10.2.10:53        0.0.0.0:*                                 
tcp   LISTEN 0      9                                     *:80              *:*    users:(("httpd",pid=9,fd=3)) 
tcp   LISTEN 0      32     [fe80::8419:a2ff:fe9a:865f]%eth0:53           [::]:*                                 
tcp   LISTEN 0      32                                [::1]:53           [::]:*                                 
```

Es lo mismo que encontró `nmap` desde fuera, ahora con nombre: el DNS en el 53 (`dnsmasq`; no sale su nombre porque cambia de usuario al arrancar), la web en el 80 (`httpd`), el HTTPS en el 443 (`socat`) y el eco en el 5000/udp (otro `socat`). La política del servidor queda así:

| Servicio | Puerto | ¿Quién lo usa? | Decisión |
|---|---|---|---|
| DNS de `oficina.lab` | 53 TCP y UDP | El resolvedor del router y la oficina | Aceptar |
| Web | 80 TCP | La oficina e internet (por el DNAT) | Aceptar |
| HTTPS | 443 TCP | La oficina | Aceptar |
| Eco | 5000 UDP | Nadie | Descartar (lo mejor sería apagarlo, pero el firewall lo tapa aunque alguien lo vuelva a encender) |
| Ping | ICMP | Diagnóstico | Aceptar |

Y lo más importante: **todo lo que no esté en la tabla, se descarta**. Es la diferencia entre una lista negra (bloquear lo malo que conoces) y una lista blanca (permitir lo bueno que conoces). Con lista blanca, un servicio nuevo que alguien arranque por error queda tapado.

### Paso 2 — La tabla y la cadena

En `nftables`, las reglas viven en **cadenas**, y las cadenas en **tablas**. La familia `inet` cubre IPv4 e IPv6 a la vez. La cadena se engancha al punto del kernel por el que pasan los paquetes **dirigidos al propio equipo** (`hook input`):

```console
srv:/# nft list ruleset
srv:/# nft add table inet filtro
srv:/# nft add chain inet filtro entrada '{ type filter hook input priority filter; policy accept; }'
```

`srv` no tenía ninguna regla. La cadena empieza con política `accept`: si la pusieras en `drop` ya, cortarías todo antes de tener las reglas que dejan pasar lo bueno. Con una sesión SSH, esa sesión también, y te quedarías fuera del servidor. Las cadenas `forward` (lo que atraviesa el equipo, el trabajo del router) y `output` (lo que sale del equipo) las verás en el 03 y en los retos.

### Paso 3 — Las reglas, en orden

Las reglas se evalúan de arriba abajo, y la primera que decide (`accept` o `drop`) termina el recorrido:

```console
srv:/# nft add rule inet filtro entrada ct state established,related accept
srv:/# nft add rule inet filtro entrada ct state invalid drop
srv:/# nft add rule inet filtro entrada iifname lo accept
srv:/# nft add rule inet filtro entrada icmp type echo-request accept
srv:/# nft add rule inet filtro entrada meta l4proto ipv6-icmp accept
srv:/# nft add rule inet filtro entrada tcp dport '{ 53, 80, 443 }' accept
srv:/# nft add rule inet filtro entrada udp dport 53 accept
```

Una por una:

- **`ct state established,related accept`** es la que hace al firewall *con estado* (*stateful*). `conntrack` (el mismo de NAT, en Redes Linux 07) recuerda cada conexión. Todo lo que pertenece a una conexión ya aceptada (`established`) o la acompaña, como un error ICMP sobre ella (`related`), entra aquí sin mirar más. Va la primera porque es casi todo el tráfico: un paquete de una conexión ya abierta no recorre la lista entera.
- **`ct state invalid drop`**: paquetes que no encajan en ninguna conexión, como un ACK sin saludo previo. Ningún programa legítimo los envía; algunos escaneos, sí.
- **`iifname lo accept`**: lo que el equipo se manda a sí mismo (el `socat` del 443 habla con el `httpd` del 80 por `127.0.0.1`).
- **ICMP**: el ping, para diagnosticar. En IPv6, además, sin ICMPv6 no hay Neighbor Discovery (Redes Linux, 11), y sin ND no hay red. Los errores ICMP de las conexiones (como *fragmentation needed*, que PMTUD necesita en esta DMZ con MTU 1400) ya entran como `related`.
- **Los servicios**: una regla por protocolo con un **conjunto** de puertos entre llaves.

### Paso 4 — Apuntar y cerrar

Al final, una regla que apunta en un log lo que ha llegado hasta aquí (todo lo que no se ha aceptado) y, después, la política `drop`:

```console
srv:/# nft add rule inet filtro entrada log prefix '"srv-descarta "' group 1
srv:/# nft chain inet filtro entrada '{ policy drop; }'
srv:/# nft list ruleset
table inet filtro {
	chain entrada {
		type filter hook input priority filter; policy drop;
		ct state established,related accept
		ct state invalid drop
		iifname "lo" accept
		icmp type echo-request accept
		meta l4proto ipv6-icmp accept
		tcp dport { 53, 80, 443 } accept
		udp dport 53 accept
		log prefix "srv-descarta " group 1
	}
}
srv:/# exit
```

`log` no decide nada: apunta el paquete y deja que siga, y la política lo descarta. En un servidor normal, `log prefix "…"` sin más escribe en el log del kernel (`journalctl -k`). En un contenedor ese log no se ve (el kernel no deja escribir en él desde otro espacio de red), así que `group 1` manda los paquetes a un canal **NFLOG** del que puede leer cualquier programa: `tcpdump` y `tshark` en el paso 6, o `ulogd` en un servidor.

### Paso 5 — Lo que ve el atacante ahora

Repite el escaneo del 01 desde `pc3`:

```console
$ podman exec -it rl-pc3 sh
pc3:/# nmap -n 10.10.2.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-08 21:31 +0000
Nmap scan report for 10.10.2.10
Host is up (0.000096s latency).
Not shown: 997 filtered tcp ports (no-response)
PORT    STATE SERVICE
53/tcp  open  domain
80/tcp  open  http
443/tcp open  https

Nmap done: 1 IP address (1 host up) scanned in 4.63 seconds
pc3:/# nmap -n -sU -p 53,67,5000 10.10.2.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-08 21:31 +0000
Nmap scan report for 10.10.2.10
Host is up (0.000084s latency).

PORT     STATE         SERVICE
53/udp   open          domain
67/udp   open|filtered dhcps
5000/udp open|filtered upnp

Nmap done: 1 IP address (1 host up) scanned in 1.38 seconds
pc3:/# echo hola | nc -u -w1 10.10.2.10 5000
pc3:/# exit
```

Tres cambios:

- Los 997 puertos que antes daban `closed (reset)` ahora son **`filtered (no-response)`**. `nmap` ya no sabe si detrás hay algo: solo que algo se come las sondas.
- **El escaneo tarda 4,6 s en lugar de 0,1 s.** Sin respuesta, `nmap` tiene que esperar y repetir cada sonda. Con los 65535 puertos (`-p-`), lo que antes era medio segundo ahora son casi dos minutos. Un firewall no impide escanear, pero lo hace lento y ruidoso.
- En UDP, `open|filtered`: sin respuesta, `nmap` no distingue un puerto filtrado de uno abierto que se calla. El eco del 5000, que antes devolvía `hola`, ya no contesta.

Comprueba que lo que tiene que funcionar funciona:

```console
$ podman exec rl-pc1 curl -s http://10.10.2.10/
Hola desde srv
$ podman exec rl-pc1 dig +short www.oficina.lab
srv.oficina.lab.
10.10.2.10
$ podman exec rl-web curl -s http://198.51.100.2/
Hola desde srv
$ podman exec rl-srv curl -s http://198.51.100.80/
Bienvenido a internet
```

La web, el DNS (`pc1` pregunta al router y el router pregunta a `srv`) y la web publicada en internet siguen funcionando. Y el último: **`srv` sigue saliendo a internet**, aunque ninguna regla acepte el puerto de origen de la respuesta de `web`. La respuesta pertenece a una conexión que abrió `srv`, así que entra por `established`. Es la regla del estado trabajando.

### Paso 6 — Los descartes, en el log

Escucha el canal NFLOG 1 con `tcpdump` (6 paquetes y se para solo) mientras `pc3`, en segundo plano y con 2 segundos de retraso, prueba cuatro puertos cerrados:

```console
$ podman exec -d rl-pc3 sh -c 'sleep 2; nmap -n -Pn -p 21-23,5000 10.10.2.10'
a24887512457bbe19962ad4b095758318274b8cb9c36c90b63410647eab6cc26
$ podman exec rl-srv tcpdump -c 6 -U -ni nflog:1 -w /tmp/descartes.pcap
tcpdump: listening on nflog:1, link-type NFLOG (Linux netfilter log messages), snapshot length 262144 bytes
6 packets captured
6 packets received by filter
0 packets dropped by kernel
$ podman exec rl-srv tcpdump -nr /tmp/descartes.pcap
reading from file /tmp/descartes.pcap, link-type NFLOG (Linux netfilter log messages), snapshot length 262144
21:38:36.812039 IP 10.10.1.147.54859 > 10.10.2.10.22: Flags [S], seq 765304870, win 1024, options [mss 1460], length 0
21:38:36.812092 IP 10.10.1.147.54859 > 10.10.2.10.21: Flags [S], seq 765304870, win 1024, options [mss 1460], length 0
21:38:36.812094 IP 10.10.1.147.54859 > 10.10.2.10.23: Flags [S], seq 765304870, win 1024, options [mss 1460], length 0
21:38:36.812095 IP 10.10.1.147.54859 > 10.10.2.10.5000: Flags [S], seq 765304870, win 1024, options [mss 1460], length 0
21:38:38.859965 IP 10.10.1.147.54861 > 10.10.2.10.5000: Flags [S], seq 765435940, win 1024, options [mss 1460], length 0
21:38:38.859982 IP 10.10.1.147.54861 > 10.10.2.10.23: Flags [S], seq 765435940, win 1024, options [mss 1460], length 0
$ podman exec rl-srv tshark -r /tmp/descartes.pcap -T fields -e nflog.prefix -e ip.src -e tcp.dstport
srv-descarta 	10.10.1.147	22
srv-descarta 	10.10.1.147	21
srv-descarta 	10.10.1.147	23
srv-descarta 	10.10.1.147	5000
srv-descarta 	10.10.1.147	5000
srv-descarta 	10.10.1.147	23
```

```anatomia
podman exec rl-srv tshark -r /tmp/descartes.pcap -T fields -e nflog.prefix -e ip.src -e tcp.dstport
podman exec rl-srv → corre en `rl-srv`
tshark → el analizador de Wireshark en terminal
-r /tmp/descartes.pcap → lee una captura ya guardada (en vez de capturar en vivo)
-T fields → en vez del resumen, imprime solo los campos que pidas
-e nflog.prefix -e ip.src -e tcp.dstport → un `-e` por columna: prefijo del log de nftables, IP de origen y puerto de destino
```

Cada sonda descartada queda apuntada, con la huella del escaneo SYN del 01 (mismo puerto de origen, `win 1024`). Las dos últimas, dos segundos después, son los **reintentos**: `nmap` no se fía de un silencio y vuelve a preguntar (por eso tarda más). `tcpdump` no enseña el prefijo; `tshark` sí (`nflog.prefix`), y con eso, en un firewall con varias reglas `log`, sabes cuál apuntó cada paquete. Con un escaneo de 1000 puertos serían miles de líneas: en el 05 limitarás el ritmo del log.

### Paso 7 — Guardar las reglas

Las reglas viven en la memoria del kernel: al reiniciar, desaparecen. `nft list ruleset` las escribe en el mismo formato que lee `nft -f`, así que guardarlas es redirigir la salida. Pruébalo borrándolo todo y cargándolo de nuevo:

```console
$ podman exec -it rl-srv sh
srv:/# nft list ruleset > /etc/nftables.nft
srv:/# nft flush ruleset
srv:/# nft list ruleset
srv:/# nft -f /etc/nftables.nft
srv:/# nft list chain inet filtro entrada | head -3
table inet filtro {
	chain entrada {
		type filter hook input priority filter; policy drop;
srv:/# exit
$ podman cp rl-srv:/etc/nftables.nft exercises/02-firewall-host/srv.nft
```

En un servidor con systemd, el servicio `nftables` carga un archivo así al arrancar (en Debian y Ubuntu, `/etc/nftables.conf`). Aquí, la copia en `exercises/02-firewall-host/srv.nft` es tu configuración. La de [`solution/srv.nft`](solution/srv.nft) lleva comentarios y se puede cargar varias veces sin duplicar reglas.

## Verifica

```console
$ bash exercises/02-firewall-host/check.sh
```

Comprueba la cadena (política, orden y log), que los servicios de la tabla del paso 1 funcionan, que el eco y el 22 están tapados, la captura del log y tu archivo de reglas.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Borra la regla `ct state established,related accept`. ¿Qué deja de funcionar? ¿Por qué la web de `srv` sigue funcionando para `pc1`? Vuelve a ponerla en su sitio, la primera.
2. ⭐⭐ Para la oficina, mejor **rechazar** que descartar: que un error de configuración en un PC falle al momento en lugar de esperar. Haz que lo que llega de `10.10.1.0/24` y no se acepta se rechace (con un RST si es TCP), y que lo de fuera se siga descartando. ¿Qué ve ahora `nmap` desde `pc3`? ¿Y desde internet?
3. ⭐⭐ Limita la regla del log a 5 paquetes por segundo. Con un `nmap -n 10.10.2.10` desde `pc3`, ¿cuántos paquetes llegan a la regla y cuántos se apuntan?
4. ⭐⭐⭐ Firewall de salida: si alguien toma `srv`, lo primero que hará es descargar herramientas o llamar a casa. Haz que `srv` no pueda **iniciar** conexiones (solo responder), y comprueba que la web, el DNS y el ping de la oficina siguen funcionando. Después, quita esa cadena: el resto del taller cuenta con que `srv` sale a internet.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `nft -a list chain …` te da el número de cada regla (*handle*); `nft delete rule … handle N`. Prueba la salida de `srv` a internet. Para la web: ¿qué regla acepta los paquetes que llegan al 80?
- **2.** La acción `reject` (en lugar de `drop`), con `with tcp reset` o `with icmpx admin-prohibited`. Van al final, después del `log`.
- **3.** `limit rate N/second` delante de `log`. `nft replace rule … handle N` cambia una regla en su sitio. Para contar, la palabra `counter` en una regla (y `nft list chain` para ver la cuenta).
- **4.** Una segunda cadena con `hook output`. ¿Qué regla de la entrada te sirve también aquí?

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** Sin ella, `podman exec rl-srv curl --max-time 3 http://198.51.100.80/` se queda esperando. `nft insert rule` pone una regla al principio.
- **2.** `nft add rule inet filtro entrada ip saddr 10.10.1.0/24 meta l4proto tcp reject with tcp reset` y otra igual sin `meta l4proto tcp` y con `with icmpx admin-prohibited`.
- **3.** `nft replace rule inet filtro entrada handle N counter limit rate 5/second counter log prefix '"srv-descarta "' group 1`: el primer `counter` cuenta lo que llega y el segundo lo que pasa el límite.
- **4.** `nft add chain inet filtro salida '{ type filter hook output priority filter; policy drop; }'` y, dentro, `ct state established,related accept` y `oifname lo accept`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Nada que limpiar: el ejercicio 03 parte de esta oficina, con el firewall de `srv` puesto. Si la apagas o reinicias, `bash scripts/escenario.sh 02` la reconstruye.

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `ss -tulnp` | Qué escucha el equipo y qué proceso |
| `nft add table inet T` / `nft add chain inet T C '{ type filter hook input priority filter; policy accept; }'` | Crear tabla y cadena de entrada |
| `nft add rule inet T C ct state established,related accept` | La regla del estado |
| `nft add rule inet T C tcp dport '{ 80, 443 }' accept` | Aceptar un conjunto de puertos |
| `nft add rule inet T C log prefix '"P "' group 1` | Apuntar en el canal NFLOG 1 |
| `nft chain inet T C '{ policy drop; }'` | Cambiar la política de una cadena |
| `nft -a list chain inet T C` / `nft delete rule inet T C handle N` | Ver los números de las reglas / borrar una |
| `nft list ruleset > archivo` / `nft -f archivo` / `nft flush ruleset` | Guardar / cargar / borrarlo todo |
| `tcpdump -ni nflog:1` / `tshark -e nflog.prefix` | Leer el log de NFLOG |
