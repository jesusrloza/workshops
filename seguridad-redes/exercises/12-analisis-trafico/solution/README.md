# Soluciones · 12

Los hallazgos están en [`hallazgos.txt`](hallazgos.txt). Lo que hizo cada equipo, en [`../trafico.sh`](../trafico.sh).

**1.** Cada conexión TCP tiene un número de flujo (`tcp.stream`). El de la primera petición de la baliza vista en la `wan`, y la conversación entera:

```console
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -Y 'http.request.uri contains "ping?h=pc2" && frame.interface_name == "wan"' -T fields -e tcp.stream | head -n 1
1
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -q -z follow,http,ascii,1
===================================================================
Follow: http,ascii
Filter: tcp.stream eq 1
Node 0: 198.51.100.2:42574
Node 1: 198.51.100.80:80
188
GET /api/v2/ping?h=pc2 HTTP/1.1
Host: www.ejemplo.org
User-Agent: Mozilla/5.0
Accept: */*
Via: 1.1 router.oficina.lab (squid)
Cache-Control: max-age=259200
Connection: keep-alive


	107
HTTP/1.1 404 Not Found
Date: Sat, 12 Dec 2026 21:15:48 GMT
Connection: close
Content-type: text/html


	124
<HTML><HEAD><TITLE>404 Not Found</TITLE></HEAD>
<BODY><H1>404 Not Found</H1>
The requested URL was not found
</BODY></HTML>

===================================================================
```

Un 404: en este laboratorio no hay nadie al otro lado. En un caso real, la respuesta llevaría las órdenes, y por eso vale la pena guardarla. Squid añadió `Via: 1.1 router.oficina.lab (squid)` (el aviso del 10 sobre `via off`) y `Cache-Control`. Para internet, quien pide es el router (`198.51.100.2`), no `pc2`: para saber quién fue hay que mirar la `lan` o el registro de Squid.

**2.** La regla, en [`tunel.rules`](tunel.rules). `bsize` mide el *buffer* entero, aquí el nombre consultado:

```text
alert dns 10.10.0.0/16 any -> any 53 (msg:"OFICINA posible túnel DNS: nombre consultado muy largo"; dns.query; bsize:>60; classtype:policy-violation; sid:1000030; rev:1;)
```

Suricata lee la captura con `-r` como si fuera tráfico en vivo. Con `-S` carga solo esta regla y con `-l` escribe en otro directorio, para no mezclar con el Suricata que sigue corriendo:

```console
$ podman cp exercises/12-analisis-trafico/solution/tunel.rules rl-router:/tmp/tunel.rules
$ podman exec rl-router sh -c 'mkdir -p /tmp/sr && suricata -r /tmp/oficina.pcapng -S /tmp/tunel.rules -l /tmp/sr --set "vars.address-groups.HOME_NET=[10.10.0.0/16,198.51.100.2]" && cat /tmp/sr/fast.log'
i: suricata: This is Suricata version 7.0.14 RELEASE running in USER mode
i: runmodes: thread stack size of 131072 to too small: setting to 512k
W: threshold-config: can't suppress sid 2100366, gid 1: unknown rule
i: threads: Threads created -> RX: 1 W: 12 FM: 1 FR: 1   Engine started.
i: suricata: Signal Received.  Stopping engine.
i: pcap: read 1 file, 2814 packets, 273071 bytes
12/12/2026-21:16:15.354813  [**] [1:1000030:1] OFICINA posible túnel DNS: nombre consultado muy largo [**] [Classification: Potential Corporate Privacy Violation] [Priority: 1] {UDP} 10.10.1.20:59226 -> 10.10.1.254:53
12/12/2026-21:16:15.033991  [**] [1:1000030:1] OFICINA posible túnel DNS: nombre consultado muy largo [**] [Classification: Potential Corporate Privacy Violation] [Priority: 1] {UDP} 10.10.1.20:54491 -> 10.10.1.254:53
12/12/2026-21:16:14.713282  [**] [1:1000030:1] OFICINA posible túnel DNS: nombre consultado muy largo [**] [Classification: Potential Corporate Privacy Violation] [Priority: 1] {UDP} 10.10.1.20:54990 -> 10.10.1.254:53
12/12/2026-21:16:15.676482  [**] [1:1000030:1] OFICINA posible túnel DNS: nombre consultado muy largo [**] [Classification: Potential Corporate Privacy Violation] [Priority: 1] {UDP} 10.10.1.20:60183 -> 10.10.1.254:53
```

(El aviso `W:` es la supresión del 11: con `-S` no está cargada la regla de ET que suprime.) Cuatro de cinco. La quinta es el final del archivo, `5.766572612c3535352d303130340a.sync.cdn-fotos.example`: 52 caracteres, por debajo del umbral. Un atacante que conozca la regla trocea en pedazos de 40 y pasa sin alerta. Contra eso sirve más **contar** (muchos nombres distintos bajo un mismo dominio en poco tiempo, con un `threshold` como el del 11) que medir cada nombre.

Las cuatro alertas salen solo por la `lan`: la regla pide origen `10.10.0.0/16`, y en la `wan` las mismas consultas salen del router.

Probar reglas sobre capturas guardadas es la forma normal de afinarlas: se repite el mismo tráfico todas las veces que haga falta, sin montar el ataque otra vez.

**3.** El filtro de captura va **antes** de las interfaces. Si se pone después, se aplica solo a la última. Con `-i wan -i lan -f 'udp port 53'`, la `lan` guardó solo el DNS y la `wan` todo (2218 paquetes en lugar de 30). Bien puesto, con `trafico.sh` en marcha y una captura completa a la vez para comparar:

```console
$ bash exercises/12-analisis-trafico/trafico.sh
✔ tráfico en marcha durante un minuto: captura ya
$ podman exec -d rl-router tshark -i wan -i lan -a duration:60 -q -w /tmp/completa.pcapng
$ podman exec rl-router tshark -f 'udp port 53' -i wan -i lan -a duration:60 -q -w /tmp/dns.pcapng
Capturing on 'wan' and 'lan'
30 packets captured
$ podman exec rl-router sh -c 'ls -l /tmp/completa.pcapng /tmp/dns.pcapng'
-rw-------    1 root     root        368688 Dec 12 21:21 /tmp/completa.pcapng
-rw-------    1 root     root          5572 Dec 12 21:21 /tmp/dns.pcapng
```

30 paquetes y 5,5 KB, frente a 2810 y 360 KB: 66 veces menos. En una red de verdad, la diferencia es entre guardar días o guardar minutos. A cambio, **lo que no pasó el filtro no existe**: con solo el DNS habrías encontrado el túnel, pero no el escaneo, ni la fuerza bruta, ni la baliza. Para buscar lo que no sabes que buscas, mejor capturarlo todo y filtrar al leer (`-Y`). Para vigilar algo concreto durante días, un filtro de captura.

**4.** [`beacons.sh`](beacons.sh) saca, para cada conexión nueva (SYN sin ACK), el origen, el destino y el momento. `awk` acumula por pareja los intervalos y sus cuadrados, que es lo que hace falta para la media y la desviación. Marca como baliza lo que tiene al menos 4 intervalos con una desviación de menos de medio segundo:

```console
$ podman cp exercises/12-analisis-trafico/solution/beacons.sh rl-router:/tmp/beacons.sh
$ podman exec rl-router sh /tmp/beacons.sh /tmp/oficina.pcapng
10.10.1.10 -> 10.10.1.254:3128       5 intervalos  media   8.8 s  desviación  3.5 s
10.10.1.148 -> 10.10.2.10:22        14 intervalos  media   0.1 s  desviación  0.0 s
10.10.1.20 -> 10.10.1.254:3128      10 intervalos  media   5.0 s  desviación  0.0 s  ← baliza
198.51.100.2 -> 198.51.100.80:80    16 intervalos  media   3.1 s  desviación  1.7 s
```

`pc1` (desviación de 3,5 s) es una persona; `pc2`, un reloj. La fuerza bruta de `pc3` también es regular, pero con una media de 0,1 s: eso no es una baliza sino una ráfaga, y por eso el detector exige una media de más de 1 segundo. El router hacia `web` mezcla lo de `pc1` y lo de `pc2`, porque Squid hace las peticiones por los dos: otra vez, la `lan` dice más que la `wan`.

Las herramientas de verdad (RITA, sobre los registros de Zeek, por ejemplo) hacen lo mismo con más estadística: toleran el *jitter*, miran tamaños de respuesta y trabajan sobre días de tráfico.
