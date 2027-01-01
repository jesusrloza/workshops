# 09 · DNS: nombres en lugar de números

> **Objetivo:** dar nombre a los equipos de la oficina con una zona DNS propia, `oficina.lab`, montar en el router el resolvedor que usan los PCs (con su caché) y aprender a preguntar con `dig`. Verás la diferencia entre un servidor **autoritativo** (el que sabe la respuesta) y un **resolvedor** (el que la busca por ti), qué significan el TTL y los tipos de registro, y qué pasa cuando un equipo no tiene DNS.

![DNS: pc1 pregunta al resolvedor del router; este pregunta a srv por los nombres de oficina.lab y a web por los de internet, y guarda las respuestas en su caché](../../docs/assets/diagrams/dns.svg)

Sigues con la oficina del 08. Tendrás tres servidores DNS, cada uno con su papel:

| Servidor | Dónde | Papel |
|---|---|---|
| `srv` (`10.10.2.10`) | DMZ | **Autoritativo** de `oficina.lab`: es la fuente de verdad de esos nombres |
| `web` (`198.51.100.80`) | internet | Autoritativo de `ejemplo.org`: hace de "DNS de internet" |
| `router` (`10.10.1.254`) | LAN | **Resolvedor** de la oficina: los PCs le preguntan todo a él, y él sabe a quién preguntar |

## Antes de empezar

```console
$ bash exercises/09-dns/check.sh --pre
```

Si apagaste los equipos o reiniciaste, la pista te dirá cómo reconstruir la oficina con `bash scripts/escenario.sh 08`.

## Pasos

### Paso 1 — La zona `oficina.lab`, en `srv`

Otra vez **dnsmasq**, ahora como servidor DNS. La configuración es [`oficina.conf`](oficina.conf):

```console
$ cat exercises/09-dns/oficina.conf
# Servidor DNS autoritativo de la zona oficina.lab (dnsmasq, en srv)
interface=eth0
bind-interfaces
no-resolv                       # no pregunta a nadie más
no-hosts                        # no usa el /etc/hosts del equipo
local=/oficina.lab/             # oficina.lab es suya: lo que no esté aquí, no existe
local-ttl=300                   # las respuestas valen 5 minutos
host-record=router.oficina.lab,10.10.1.254
host-record=pc1.oficina.lab,10.10.1.10
host-record=pc2.oficina.lab,10.10.1.20
host-record=srv.oficina.lab,10.10.2.10
cname=www.oficina.lab,srv.oficina.lab
mx-host=oficina.lab,srv.oficina.lab,10
txt-record=oficina.lab,"v=spf1 mx -all"
log-queries
log-facility=/var/log/dnsmasq.log
$ podman cp exercises/09-dns/oficina.conf rl-srv:/etc/oficina.conf
$ podman exec rl-srv dnsmasq --conf-file=/etc/oficina.conf
$ podman exec rl-srv ss -ulnp sport = :53
State  Recv-Q Send-Q                    Local Address:Port Peer Address:PortProcess
UNCONN 0      0                             127.0.0.1:53        0.0.0.0:*
UNCONN 0      0                            10.10.2.10:53        0.0.0.0:*
UNCONN 0      0                                 [::1]:53           [::]:*
UNCONN 0      0      [fe80::f46f:47ff:fecb:bd62]%eth0:53           [::]:*
```

Cada línea `host-record`, `cname`, `mx-host` o `txt-record` es un **registro** de la zona:

| Tipo | Para qué | Aquí |
|---|---|---|
| **A** | Nombre → dirección IPv4 | `srv.oficina.lab` → `10.10.2.10` |
| **PTR** | Dirección → nombre (búsqueda inversa). `host-record` crea el A y el PTR a la vez | `10.10.2.10` → `srv.oficina.lab` |
| **CNAME** | Un alias: "este nombre es otro nombre" | `www` → `srv` |
| **MX** | Qué servidor recibe el correo del dominio, con su prioridad | `srv`, prioridad 10 |
| **TXT** | Texto libre. Se usa para verificaciones y para políticas de correo como SPF | `"v=spf1 mx -all"` |

DNS usa el puerto **53**, por UDP (y por TCP para respuestas grandes). Este servidor solo escucha en sus propias direcciones, no en `0.0.0.0`.

### Paso 2 — `dig`: preguntar a un servidor concreto

`dig` es la herramienta para hablar DNS. Con `@` eliges a qué servidor preguntas:

```console
$ podman exec rl-pc1 dig @10.10.2.10 srv.oficina.lab

; <<>> DiG 9.20.30 <<>> @10.10.2.10 srv.oficina.lab
; (1 server found)
;; global options: +cmd
;; Got answer:
;; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 52678
;; flags: qr aa rd ra; QUERY: 1, ANSWER: 1, AUTHORITY: 0, ADDITIONAL: 1

;; OPT PSEUDOSECTION:
; EDNS: version: 0, flags:; udp: 1232
;; QUESTION SECTION:
;srv.oficina.lab.		IN	A

;; ANSWER SECTION:
srv.oficina.lab.	300	IN	A	10.10.2.10

;; Query time: 0 msec
;; SERVER: 10.10.2.10#53(10.10.2.10) (UDP)
;; WHEN: Tue Dec 08 00:52:32 UTC 2026
;; MSG SIZE  rcvd: 60
```

Lo importante, de arriba abajo:

- `status: NOERROR`: la consulta fue bien. Los otros que verás son `NXDOMAIN` (el nombre no existe) y `REFUSED` (no te contesto).
- `flags: … aa …`: *authoritative answer*, la respuesta viene de quien manda en esa zona.
- `QUESTION SECTION`: lo que preguntaste. Sin decir tipo, `dig` pide el registro `A`.
- `ANSWER SECTION`: la respuesta. El `300` es el **TTL**: cuántos segundos se puede guardar en caché.
- `SERVER`: quién contestó y por qué protocolo.

Con `+short`, solo la respuesta. Prueba los otros tipos:

```console
$ podman exec rl-pc1 dig @10.10.2.10 +short www.oficina.lab
srv.oficina.lab.
10.10.2.10
$ podman exec rl-pc1 dig @10.10.2.10 +short MX oficina.lab
10 srv.oficina.lab.
$ podman exec rl-pc1 dig @10.10.2.10 +short TXT oficina.lab
"v=spf1 mx -all"
$ podman exec rl-pc1 dig @10.10.2.10 +short -x 10.10.1.10
pc1.oficina.lab.
```

`www` es un alias de `srv`, así que la respuesta trae el CNAME **y** la IP de `srv`. `-x` hace la búsqueda inversa (PTR).

Y dos respuestas negativas distintas:

```console
$ podman exec rl-pc1 sh -c 'dig @10.10.2.10 noexiste.oficina.lab | grep status'
;; ->>HEADER<<- opcode: QUERY, status: NXDOMAIN, id: 36809
$ podman exec rl-pc1 sh -c 'dig @10.10.2.10 ejemplo.org | grep status'
;; ->>HEADER<<- opcode: QUERY, status: REFUSED, id: 43710
```

`NXDOMAIN`: "`oficina.lab` es mía, y ese nombre no existe". `REFUSED`: "`ejemplo.org` no es asunto mío, y no busco nombres para otros". Un autoritativo solo responde de lo suyo.

### Paso 3 — El "DNS de internet"

En `web`, un autoritativo para `ejemplo.org`, con las mismas opciones pero en la línea de comandos:

```console
$ podman exec rl-web dnsmasq --interface=eth0 --bind-interfaces --no-resolv --no-hosts --local=/ejemplo.org/ --host-record=ejemplo.org,198.51.100.80 --host-record=www.ejemplo.org,198.51.100.80 --local-ttl=3600
$ podman exec rl-pc1 dig @198.51.100.80 +short ejemplo.org
198.51.100.80
```

En la internet real, encontrar el servidor de un dominio lleva varios saltos: los servidores raíz dicen quién lleva `.org`, y estos, quién lleva `ejemplo.org`. Aquí te ahorras esos saltos, pero la idea es la misma: cada zona tiene sus autoritativos.

### Paso 4 — El resolvedor del router

Los PCs no deberían tener que saber a qué servidor preguntar cada nombre. Para eso está el **resolvedor**: recibe todas las preguntas y las reenvía a quien corresponda. Su configuración es [`resolvedor.conf`](resolvedor.conf):

```console
$ cat exercises/09-dns/resolvedor.conf
# Resolvedor DNS de la oficina (dnsmasq, en el router): pregunta por los equipos de la LAN
port=53
interface=lan
bind-interfaces
no-resolv                       # no usa el /etc/resolv.conf del router
no-hosts
server=/oficina.lab/10.10.2.10  # lo de oficina.lab, al servidor de la DMZ
server=/1.10.10.in-addr.arpa/10.10.2.10   # y las búsquedas inversas de la LAN y la DMZ
server=/2.10.10.in-addr.arpa/10.10.2.10
server=198.51.100.80            # el resto, al DNS de internet
cache-size=1000
log-queries
log-facility=/var/log/dnsmasq-dns.log
pid-file=/run/dnsmasq-dns.pid   # otro proceso distinto del DHCP del ejercicio 08
$ podman cp exercises/09-dns/resolvedor.conf rl-router:/etc/resolvedor.conf
$ podman exec rl-router dnsmasq --conf-file=/etc/resolvedor.conf
$ podman exec rl-router ss -ulnp
State  Recv-Q Send-Q                   Local Address:Port Peer Address:PortProcess
UNCONN 0      0                            127.0.0.1:53        0.0.0.0:*
UNCONN 0      0                          10.10.1.254:53        0.0.0.0:*
UNCONN 0      0                          0.0.0.0%lan:67        0.0.0.0:*
UNCONN 0      0                                [::1]:53           [::]:*
UNCONN 0      0      [fe80::60b5:e0ff:feeb:bb31]%lan:53           [::]:*
```

El router tiene ahora **dos** `dnsmasq`: el de DHCP del 08 (puerto 67) y este (puerto 53). Cada uno con su archivo de PID, para poder pararlos por separado: a partir de ahora, **no uses `pkill dnsmasq`** en el router, que los para los dos.

`in-addr.arpa` es el dominio especial de las búsquedas inversas: la IP se escribe al revés (`10.2.10.10.in-addr.arpa` es `10.10.2.10`). Pregunta al resolvedor:

```console
$ podman exec rl-pc1 dig @10.10.1.254 www.oficina.lab

; <<>> DiG 9.20.30 <<>> @10.10.1.254 www.oficina.lab
; (1 server found)
;; global options: +cmd
;; Got answer:
;; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 20780
;; flags: qr aa rd ra; QUERY: 1, ANSWER: 2, AUTHORITY: 0, ADDITIONAL: 1

;; OPT PSEUDOSECTION:
; EDNS: version: 0, flags:; udp: 1232
;; QUESTION SECTION:
;www.oficina.lab.		IN	A

;; ANSWER SECTION:
www.oficina.lab.	300	IN	CNAME	srv.oficina.lab.
srv.oficina.lab.	300	IN	A	10.10.2.10

;; Query time: 0 msec
;; SERVER: 10.10.1.254#53(10.10.1.254) (UDP)
;; WHEN: Tue Dec 08 00:52:39 UTC 2026
;; MSG SIZE  rcvd: 89
$ podman exec rl-pc1 dig @10.10.1.254 +short -x 10.10.2.10
srv.oficina.lab.
```

Misma respuesta, pero ahora `pc1` solo ha hablado con el router.

### Paso 5 — La caché y el TTL

Pregunta dos veces por un nombre de internet, dejando pasar unos segundos entre una y otra:

```console
$ podman exec rl-pc1 dig @10.10.1.254 +noall +answer +stats ejemplo.org
ejemplo.org.		3600	IN	A	198.51.100.80
;; Query time: 1 msec
;; SERVER: 10.10.1.254#53(10.10.1.254) (UDP)
;; WHEN: Tue Dec 08 00:52:39 UTC 2026
;; MSG SIZE  rcvd: 56
$ podman exec rl-pc1 dig @10.10.1.254 +noall +answer +stats ejemplo.org
ejemplo.org.		3597	IN	A	198.51.100.80
;; Query time: 0 msec
;; SERVER: 10.10.1.254#53(10.10.1.254) (UDP)
;; WHEN: Tue Dec 08 00:52:42 UTC 2026
;; MSG SIZE  rcvd: 56
$ podman exec rl-router grep ejemplo.org /var/log/dnsmasq-dns.log
Dec  8 00:52:39 dnsmasq[26]: query[A] ejemplo.org from 10.10.1.10
Dec  8 00:52:39 dnsmasq[26]: forwarded ejemplo.org to 198.51.100.80
Dec  8 00:52:39 dnsmasq[26]: reply ejemplo.org is 198.51.100.80
Dec  8 00:52:42 dnsmasq[26]: query[A] ejemplo.org from 10.10.1.10
Dec  8 00:52:42 dnsmasq[26]: cached ejemplo.org is 198.51.100.80
```

La primera vez, el router la **reenvió** (`forwarded`) a `web`. La segunda, contestó de su **caché** (`cached`), sin preguntar a nadie, y el TTL ya no es 3600 sino 3597: le quedan 3597 segundos de validez. Cuando llegue a 0, el router volverá a preguntar. La caché ahorra tiempo y tráfico; el precio es que un cambio en un registro no se ve en todas partes hasta que caducan las copias (el reto 4 lo pone a prueba).

```anatomia
dig @10.10.1.254 +noall +answer +stats ejemplo.org
@10.10.1.254                 → a qué servidor preguntar (sin @, al de /etc/resolv.conf)
+noall                       → no mostrar nada…
+answer                      → …salvo la respuesta…
+stats                       → …y las estadísticas (tiempo, servidor)
ejemplo.org                  → el nombre (sin tipo: A)
```

### Paso 6 — Los equipos usan el DNS

`dig @…` pregunta directamente a un servidor. Los programas normales (`ping`, `curl`) usan el que diga `/etc/resolv.conf`, y `pc1`, configurado a mano en el ejercicio 03, no tiene:

```console
$ podman exec rl-pc1 ping -c1 -W1 srv.oficina.lab
ping: srv.oficina.lab: Try again
$ podman exec rl-pc1 sh -c 'echo nameserver 10.10.1.254 > /etc/resolv.conf'
$ podman exec rl-pc1 ping -c1 srv.oficina.lab
PING srv.oficina.lab (10.10.2.10) 56(84) bytes of data.
64 bytes from srv.oficina.lab (10.10.2.10): icmp_seq=1 ttl=63 time=0.047 ms

--- srv.oficina.lab ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.047/0.047/0.047/0.000 ms
$ podman exec rl-pc1 curl -s http://www.oficina.lab/
Hola desde srv
$ podman exec rl-pc1 getent hosts ejemplo.org
198.51.100.80     ejemplo.org  ejemplo.org
```

*Try again*: sin servidor DNS, el nombre no se puede resolver (y `ping` ni siquiera llega a enviar nada). `getent hosts` resuelve un nombre como lo haría cualquier programa, sin ser una herramienta de DNS: es la mejor forma de comprobar "¿qué ve este equipo?".

`pc3` no necesita nada: recibió el DNS por DHCP en el ejercicio 08.

```console
$ podman exec rl-pc3 curl -s http://ejemplo.org/
Bienvenido a internet
```

> 🛡️ **En seguridad:** el DNS es un objetivo clásico. Quien controla tu resolvedor decide a qué IP vas cuando escribes un nombre (por eso el servidor DHCP falso del 08 también se anunciaba como DNS). Y es también un canal de fuga: un programa malicioso puede sacar datos dentro de consultas DNS, que casi nunca se bloquean. Los logs del resolvedor (`log-queries`) son una fuente muy valiosa para detectarlo.

## Verifica

Deja la zona en `srv`, el DNS de internet en `web`, el resolvedor en el router y `pc1` usándolo:

```console
$ bash exercises/09-dns/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Añade a la zona una impresora, `impresora.oficina.lab` → `10.10.1.50`, y comprueba que se resuelve en los dos sentidos pasando por el resolvedor.
2. ⭐⭐ Desde `pc3`, `ping srv` (sin `.oficina.lab`) falla. Haz que funcione, sin tocar `pc3` a mano: que se lo diga el DHCP.
3. ⭐⭐ Captura en la `wan` del router las consultas que salen a internet mientras `pc3` resuelve `www.ejemplo.org`. ¿Qué podría saber de ti tu operador?
4. ⭐⭐⭐ Cambia en `web` la IP de `ejemplo.org` a `198.51.100.81`. ¿Qué responde `web`? ¿Y el resolvedor del router? ¿Cómo lo arreglas sin esperar una hora? (Al terminar, vuelve a dejarla en `.80`.)

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Una línea más en `/etc/oficina.conf` de `srv` y reinicia su `dnsmasq` (en `srv` solo hay uno: ahí sí vale `pkill`).
- **2.** `resolv.conf` admite una línea `search DOMINIO`. DHCP tiene una opción para enviarla, y en dnsmasq se llama `domain=`. Recuerda que el DHCP del router tiene su propio PID.
- **3.** `tcpdump -ni wan udp port 53`. Fíjate en el tipo de consulta (`A?`, `AAAA?`).
- **4.** Pregunta a cada servidor con `@`. dnsmasq vacía su caché al recibir la señal `HUP`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `echo host-record=impresora.oficina.lab,10.10.1.50 >> /etc/oficina.conf`, `pkill dnsmasq` y otra vez `dnsmasq --conf-file=/etc/oficina.conf`. Desde `pc1`: `dig +short impresora.oficina.lab` y `dig +short -x 10.10.1.50`.
- **2.** En el router: `echo domain=oficina.lab >> /etc/dhcp.conf`, `kill $(cat /run/dnsmasq.pid)` y vuelve a arrancarlo. En `pc3`, otro `udhcpc`.
- **3.** Salen en claro: el nombre de cada web que visitas, aunque la web vaya cifrada.
- **4.** `web` responde la nueva; el router, la vieja, hasta que caduque su TTL. `kill -HUP $(cat /run/dnsmasq-dns.pid)` en el router vacía la caché.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza (después del ejercicio 10)

El bloque 2 termina en el próximo ejercicio, con esta oficina: no borres nada. `bash scripts/escenario.sh 09` la deja como al final de este ejercicio. Cuando termines el 10:

```console
$ bash scripts/cleanup.sh -y
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `dig @SERVIDOR NOMBRE [TIPO]` | Preguntar a un servidor DNS concreto (tipos: A, AAAA, MX, TXT, CNAME…) |
| `dig +short …` / `dig +noall +answer …` | Solo la respuesta |
| `dig -x IP` | Búsqueda inversa (PTR) |
| `getent hosts NOMBRE` | Resolver como lo hacen los programas (usa `/etc/resolv.conf`) |
| `echo nameserver IP > /etc/resolv.conf` | Decirle a un Linux qué DNS usar |
| `dnsmasq --conf-file=F` | Servidor DNS (autoritativo con `local=`, resolvedor con `server=`) |
| `kill $(cat PIDFILE)` / `kill -HUP …` | Parar un dnsmasq concreto / vaciar su caché |
