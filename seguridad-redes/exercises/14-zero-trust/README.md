# 14 · Segmentación y zero trust

> **Objetivo:** dejar de fiarte de un equipo solo porque está dentro de la LAN. Partes de un equipo comprometido, `pc3`, y le quitas lo que no necesita: un firewall en cada equipo para el tráfico entre vecinos, permisos por equipo en el router y, para el panel de administración, entrar por **quién eres** (un certificado) y no por **desde dónde vienes** (una IP).

![pc3, un equipo comprometido de la LAN, ya no llega a lo que no necesita. Este-oeste: pc1 y pc3 hablan sin pasar por el router, así que es el firewall de host de pc1 el que corta su SSH a pc3. Norte-sur: el router deja la web de srv a toda la LAN y el SSH solo a @admins (pc1 y la VPN de ana). El panel está detrás de nginx, en /admin/: entra el certificado de ana firmado por la CA; sin él, 403, venga de la IP que venga](../../docs/assets/diagrams/zero-trust.svg)

Sigues con la red del 12. En el 12, `pc3` abrió 15 conexiones SSH seguidas contra `srv`: alguien lo controlaba. Ahora la pregunta es otra: **¿hasta dónde llega un equipo de la LAN que ya no es tuyo?**

Hasta aquí el firewall del router ha separado **zonas** (LAN, DMZ, internet) y ha confiado en todo lo que hay dentro de cada una. Es el modelo del castillo con foso: difícil entrar y fácil moverse una vez dentro. **Zero trust** le da la vuelta: ninguna conexión se acepta por venir de dentro; cada una tiene que justificar quién la pide y para qué. En la práctica se apoya en dos ideas:

- **Microsegmentación:** cada equipo o servicio es su propio segmento, con solo los flujos que necesita. Lo que no está permitido, se descarta, también entre vecinos.
- **Identidad en cada acceso:** la IP de origen dice dónde está un equipo, no quién lo usa. Los servicios sensibles piden una identidad (una clave, un certificado) en cada conexión.

## Antes de empezar

```console
$ bash exercises/14-zero-trust/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 12` reconstruye la red (tarda un par de minutos: repite la captura del 12).

## Pasos

### Paso 1 — Lo que alcanza un equipo de dentro

Ponte en el lugar de quien controla `pc3` y mira qué tiene a su alcance en la LAN y en `srv`. `-F` mira los 100 puertos más comunes y `--open` enseña solo los abiertos:

```console
$ podman exec -it rl-pc3 sh
pc3:/# nmap -n -F --open 10.10.1.0/24 10.10.2.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-15 17:40 +0000
Nmap scan report for 10.10.1.10
Host is up (0.0000070s latency).
Not shown: 99 closed tcp ports (reset)
PORT   STATE SERVICE
22/tcp open  ssh
MAC Address: 6E:5F:39:77:C9:28 (Unknown)

Nmap scan report for 10.10.1.254
Host is up (0.000013s latency).
Not shown: 98 closed tcp ports (reset)
PORT     STATE SERVICE
53/tcp   open  domain
3128/tcp open  squid-http
MAC Address: B6:1E:63:59:A8:7F (Unknown)

Nmap scan report for 10.10.2.10
Host is up (0.00015s latency).
Not shown: 96 filtered tcp ports (no-response)
Some closed ports may be reported as filtered due to --defeat-rst-ratelimit
PORT     STATE SERVICE
22/tcp   open  ssh
80/tcp   open  http
443/tcp  open  https
8443/tcp open  https-alt

Nmap done: 257 IP addresses (5 hosts up) scanned in 3.68 seconds
pc3:/# ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new ana@10.10.1.10 true
Warning: Permanently added '10.10.1.10' (ED25519) to the list of known hosts.
ana@10.10.1.10: Permission denied (publickey,password,keyboard-interactive).
pc3:/# exit
```

Lo que ve `pc3`:

| Equipo | Puertos | ¿Lo necesita `pc3`? |
|---|---|---|
| `pc1` | 22 (SSH, para el bastión del 06) | No: `pc1` es el equipo de `ana`, no un servidor |
| router | 53 (DNS) y 3128 (proxy) | Sí: sin ellos no resuelve nombres ni navega |
| `srv` | 80 y 443 (la web) | Sí: es la web de la oficina |
| `srv` | 22 (SSH) y 8443 (el panel) | No: `pc3` no administra nada |

`pc2` (la CA) no aparece porque no tiene nada abierto. Las respuestas de `pc1` llegan sin pasar por el router, y `nmap` incluso ve su MAC: `pc1` y `pc3` están en la misma red y hablan **directamente**. El firewall del router no ve ese tráfico: entre vecinos de la LAN (el tráfico **este-oeste**) no hay nadie que filtre.

Al SSH de `pc1` no entra, porque solo acepta claves (06). Pero ya puede intentarlo cuantas veces quiera, y el día que `sshd` tenga un fallo, `pc3` es el primero en la cola.

### Paso 2 — Este-oeste: un firewall en cada equipo

Lo que no pasa por el router solo lo puede filtrar el propio equipo. [`pc1.nft`](pc1.nft) es un firewall de host como el de `srv` en el 02, pero más corto: `pc1` no ofrece nada más que el SSH, y solo al bastión (`srv`, `10.10.2.10`, desde el 06). Todo lo que `pc1` inicia (navegar, el DNS, su SSH a `srv`) vuelve por `ct state established`:

```console
$ podman cp exercises/14-zero-trust/pc1.nft rl-pc1:/etc/pc1.nft
$ podman exec rl-pc1 nft -f /etc/pc1.nft
$ podman exec rl-pc3 nmap -n -p 22 10.10.1.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-15 17:40 +0000
Nmap scan report for 10.10.1.10
Host is up (0.00011s latency).

PORT   STATE    SERVICE
22/tcp filtered ssh
MAC Address: 6E:5F:39:77:C9:28 (Unknown)

Nmap done: 1 IP address (1 host up) scanned in 0.30 seconds
```

`filtered`: el SSH de `pc1` sigue ahí, pero para `pc3` ya no existe. Y cada intento queda apuntado por NFLOG, como en el 02:

```console
$ podman exec -d rl-pc3 sh -c 'sleep 2; nc -w 1 10.10.1.10 22'
9d15c246c5b046ea9a47f595ea1e3de27a05edca6b58fbd87be32efb39a7fb6a
$ podman exec rl-pc1 tcpdump -ni nflog:1 -c 1
tcpdump: verbose output suppressed, use -v[v]... for full protocol decode
listening on nflog:1, link-type NFLOG (Linux netfilter log messages), snapshot length 262144 bytes
17:40:54.989576 IP 10.10.1.109.33072 > 10.10.1.10.22: Flags [S], seq 3695989264, win 64240, options [mss 1460,sackOK,TS val 2653658033 ecr 0,nop,wscale 10], length 0
1 packet captured
1 packet received by filter
0 packets dropped by kernel
```

Lo que sí tiene que seguir funcionando: `ana`, desde casa (`web`, por la VPN del 08), salta por el bastión hasta `pc1`, y `pc1` sigue navegando:

```console
$ podman exec rl-web ssh -J ana@10.10.2.10 ana@10.10.1.10 hostname
pc1
$ podman exec rl-pc1 curl -s -o /dev/null -w '%{http_code}\n' https://www.oficina.lab/
200
```

Esto es **microsegmentación**: el «segmento» ya no es la LAN entera sino cada equipo, con su propia lista de lo que entra. En una empresa no se escribe equipo a equipo: lo reparte la herramienta de gestión de los portátiles (o el agente de seguridad que llevan instalado), pero la regla es la misma.

### Paso 3 — Norte-sur: cada flujo, para quien lo necesita

El tráfico de la LAN a la DMZ (el **norte-sur**) sí pasa por el router. La cadena `lan_dmz` del 03 abre los mismos puertos a todos los equipos de la LAN:

```console
$ podman exec rl-router nft list chain inet filtro lan_dmz
table inet filtro {
	chain lan_dmz {
		icmp type echo-request accept
		tcp dport { 22, 80, 443, 8443 } accept
	}
}
```

La web es para todos, pero SSH solo lo necesitan quienes administran: `pc1` y `ana` desde la VPN (`10.10.9.0/24`). Un *set* con nombre guarda esa lista, y la cadena se reescribe:

```console
$ podman exec -it rl-router sh
router:/# nft add set inet filtro admins '{ type ipv4_addr; flags interval; elements = { 10.10.1.10, 10.10.9.0/24 } }'
router:/# nft flush chain inet filtro lan_dmz
router:/# nft add rule inet filtro lan_dmz icmp type echo-request accept
router:/# nft add rule inet filtro lan_dmz tcp dport { 80, 443 } accept
router:/# nft add rule inet filtro lan_dmz ip saddr @admins tcp dport 22 accept
router:/# nft list chain inet filtro lan_dmz
table inet filtro {
	chain lan_dmz {
		icmp type echo-request accept
		tcp dport { 80, 443 } accept
		ip saddr @admins tcp dport 22 accept
	}
}
router:/# exit
```

```anatomia
nft add set inet filtro admins '{ type ipv4_addr; flags interval; elements = { 10.10.1.10, 10.10.9.0/24 } }'
admins                          → el nombre del *set*; las reglas lo usan como `@admins`
type ipv4_addr                  → qué guarda: direcciones IPv4
flags interval                  → admite rangos y redes enteras, no solo direcciones sueltas
elements = { 10.10.1.10, 10.10.9.0/24 } → el contenido inicial: `pc1` y toda la red de la VPN
```

Una lista con nombre se cambia sin tocar las reglas (`nft add element inet filtro admins '{ 10.10.1.20 }'`): las reglas dicen **qué** se permite; el *set*, **a quién**. El 8443 ya no está en la cadena: a partir de aquí el panel tampoco le funciona a `pc1`, hasta el paso siguiente. Comprueba el resultado:

```console
$ podman exec rl-pc3 nmap -n -p 22,80,443 10.10.2.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-15 17:41 +0000
Nmap scan report for 10.10.2.10
Host is up (0.00015s latency).

PORT    STATE    SERVICE
22/tcp  filtered ssh
80/tcp  open     http
443/tcp open     https

Nmap done: 1 IP address (1 host up) scanned in 1.26 seconds
$ podman exec rl-pc1 ssh ana@srv.oficina.lab hostname
srv
$ podman exec rl-web ssh ana@10.10.2.10 hostname
srv
```

`ana` entra desde `pc1` y desde casa; `pc3`, ni a intentarlo.

> 💡 **En FortiGate** esto es una política por **objetos de dirección** (un grupo `admins` como origen, `SSH` como servicio) en lugar de una por interfaz entera; y, si los usuarios se identifican, la política puede usar el usuario o grupo en vez de la IP.

### Paso 4 — El panel: por identidad, no por IP

Hasta ahora el panel de `srv` era un servicio aparte en el 8443 (el `socat` del 07), abierto a toda la LAN. Ya pedía certificado de cliente, pero era un puerto más expuesto y su acceso dependía de una regla por IP. La idea de zero trust para los servicios internos es un **proxy de acceso**: una sola puerta (aquí, el nginx del 10) que comprueba en cada petición quién la hace, y detrás de la cual están los servicios, sin publicar.

[`oficina-nginx.conf`](oficina-nginx.conf) es el del 10 con tres añadidos:

```nginx
# Quién puede entrar al panel: un certificado válido de la CA y, dentro de él, el nombre de ana
map "$ssl_client_verify:$ssl_client_s_dn" $admin {
	"~^SUCCESS:CN=ana,"  1;
	default              0;
}
…
	ssl_client_certificate /etc/tls/ca.crt;
	ssl_verify_client optional;
…
	location /admin/ {
		if ($admin = 0) { return 403; }
		proxy_pass http://127.0.0.1:8080/;
	}
```

- **`ssl_verify_client optional`** pide certificado de cliente en el 443, pero sin exigirlo: la web sigue abierta para quien no lo tenga. Con `on`, nadie sin certificado vería ni la portada.
- **`ssl_client_certificate`** es la CA del 07 (`srv` ya la tiene en `/etc/tls/ca.crt`): solo valen los certificados que ella firmó.
- **El `map`** junta dos variables de nginx: `$ssl_client_verify` (`SUCCESS` si el certificado es válido) y `$ssl_client_s_dn` (su sujeto, `CN=ana,O=Oficina Lab`). Solo si las dos encajan, `$admin` vale 1. Validar el certificado es **autenticar** (quién eres); mirar el nombre es **autorizar** (qué puedes hacer).
- **`/admin/`** reenvía al panel del 06, que sigue escuchando solo en `127.0.0.1:8080` de `srv`.

```console
$ podman cp exercises/14-zero-trust/oficina-nginx.conf rl-srv:/etc/nginx/http.d/oficina.conf
$ podman exec rl-srv nginx -t
nginx: the configuration file /etc/nginx/nginx.conf syntax is ok
nginx: configuration file /etc/nginx/nginx.conf test is successful
$ podman exec rl-srv nginx -s reload
```

Prueba las tres situaciones: `ana` con su certificado, `pc1` sin él, y `pc3` (con `-k`: a un atacante le da igual fiarse del certificado de `srv`):

```console
$ podman exec rl-pc1 curl -s --cert /root/ana.crt --key /root/ana.key https://www.oficina.lab/admin/
Panel de administración de srv
$ podman exec rl-pc1 curl -s https://www.oficina.lab/admin/
<html>
<head><title>403 Forbidden</title></head>
<body>
<center><h1>403 Forbidden</h1></center>
<hr><center>nginx</center>
</body>
</html>
$ podman exec rl-pc3 curl -sk https://10.10.2.10/admin/
<html>
<head><title>403 Forbidden</title></head>
<body>
<center><h1>403 Forbidden</h1></center>
<hr><center>nginx</center>
</body>
</html>
$ podman exec rl-pc3 curl -sk https://10.10.2.10/
Hola desde srv
```

La segunda es la importante: **la misma IP** que entra con el certificado se queda fuera sin él. La IP ya no decide nada. ¿Y si `pc3` se fabrica un certificado a nombre de `ana`?

```console
$ podman exec rl-pc3 sh -c 'openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout /tmp/falsa.key -out /tmp/falsa.crt -days 30 -subj "/O=Oficina Lab/CN=ana" 2>/dev/null'
$ podman exec rl-pc3 curl -sk --cert /tmp/falsa.crt --key /tmp/falsa.key https://10.10.2.10/admin/
<html>
<head><title>400 The SSL certificate error</title></head>
<body>
<center><h1>400 Bad Request</h1></center>
<center>The SSL certificate error</center>
<hr><center>nginx</center>
</body>
</html>
$ podman exec rl-srv tail -n 4 /var/log/nginx/access.log
10.10.1.10 - - [15/Dec/2026:17:43:15 +0000] "GET /admin/ HTTP/1.1" 403 146 "-" "curl/8.14.1" "-"
10.10.1.109 - - [15/Dec/2026:17:43:15 +0000] "GET /admin/ HTTP/1.1" 403 146 "-" "curl/8.14.1" "-"
10.10.1.109 - - [15/Dec/2026:17:43:15 +0000] "GET / HTTP/1.1" 200 15 "-" "curl/8.14.1" "-"
10.10.1.109 - - [15/Dec/2026:17:43:15 +0000] "GET /admin/ HTTP/1.1" 400 208 "-" "curl/8.14.1" "-"
```

El nombre lo puede escribir cualquiera; la firma de la CA, no. Con `optional`, un certificado que no valida no pasa a `$ssl_client_verify`: nginx corta antes con un 400.

Ya no hace falta el 8443. Para el `socat` del 07 y quita del firewall de `srv` la regla que lo abría. Los *handles* de esa cadena cambian según hayas llegado (por la guía o con `escenario.sh`), y borrar el que no es puede cerrarte el SSH; es más seguro cargar la cadena entera, la del 07 sin el 8443, desde [`solution/srv.nft`](solution/srv.nft). Empieza borrando la tabla, así que se puede cargar encima:

```console
$ podman exec rl-srv pkill -f '^socat openssl-listen:8443,'
$ podman cp exercises/14-zero-trust/solution/srv.nft rl-srv:/etc/srv.nft
$ podman exec rl-srv nft -f /etc/srv.nft
$ podman exec rl-srv nft list chain inet filtro entrada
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
		tcp dport 22 accept
		log prefix "srv-descarta " group 1
	}
}
```

> 💡 **En FortiGate** esto es el **ZTNA access proxy**: el FortiGate hace de proxy inverso, pide un certificado al equipo (el que le pone FortiClient) y decide con reglas que miran la identidad y el estado del equipo, no solo la IP.

### Paso 5 — Otra vez, desde `pc3`

Repite el escaneo del paso 1:

```console
$ podman exec rl-pc3 nmap -n -F --open 10.10.1.0/24 10.10.2.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-15 17:43 +0000
Nmap scan report for 10.10.1.254
Host is up (0.000050s latency).
Not shown: 98 closed tcp ports (reset)
PORT     STATE SERVICE
53/tcp   open  domain
3128/tcp open  squid-http
MAC Address: B6:1E:63:59:A8:7F (Unknown)

Nmap scan report for 10.10.2.10
Host is up (0.00010s latency).
Not shown: 98 filtered tcp ports (no-response)
Some closed ports may be reported as filtered due to --defeat-rst-ratelimit
PORT    STATE SERVICE
80/tcp  open  http
443/tcp open  https

Nmap done: 257 IP addresses (5 hosts up) scanned in 6.13 seconds
```

| Desde `pc3` | Antes | Ahora | Qué lo cambió |
|---|---|---|---|
| SSH de `pc1` | abierto | filtrado | Firewall de host en `pc1` (este-oeste) |
| SSH de `srv` | abierto | filtrado | `@admins` en el router (norte-sur) |
| Panel de `srv` | 8443 abierto | 403 en `/admin/` | Proxy de acceso con certificado |
| DNS, proxy y web | abiertos | abiertos | Es lo que `pc3` necesita para trabajar |

`pc3` conserva justo lo que necesita un puesto de trabajo y nada más. Si mañana cae otro equipo, el daño se queda en ese equipo: a eso se le llama limitar el **radio de impacto**. Zero trust no sustituye a lo de los ejercicios anteriores (el perímetro del 03, las claves del 06, la CA del 07): lo aplica también **dentro**.

## Verifica

```console
$ bash exercises/14-zero-trust/check.sh
```

El check mira el firewall de `pc1`, que `pc3` ya no llegue a ningún SSH pero sí a la web, que `ana` siga entrando por el bastión y en `srv`, que el 8443 esté cerrado y que `/admin/` solo se abra con el certificado de `ana`.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ `pc2` guarda la clave de la CA y no ofrece ningún servicio. Ponle también un firewall de host con política *drop*. Si no escucha nada, ¿qué gana?
2. ⭐⭐ **Autenticado no es autorizado.** Firma con la CA un certificado de cliente para `luis` y prueba `/admin/` con él. ¿Qué código devuelve y por qué? Después, deja entrar también a `luis`.
3. ⭐⭐⭐ **Sin VPN.** Dale a `ana` un certificado propio en `web` (su clave se genera en `web` y no sale de ahí) y que entre al panel por la IP pública, `198.51.100.2`, sin la VPN del 08. ¿Qué tendría que pasar para que eso fuera más seguro que la VPN, y no menos?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** [`pc1.nft`](pc1.nft) sin la línea del SSH. Piensa en el día que alguien arranque algo en `pc2` sin pensarlo, o en lo que abriría un programa malicioso.
- **2.** Los pasos del 07: petición en `pc1` con `-subj "/O=Oficina Lab/CN=luis"`, firma en `pc2` con `cliente.ext`. Para dejarle entrar, mira el `map`.
- **3.** Igual que el 2, pero la petición sale de `web`. `web` ya tiene la CA en `/root/oficina-ca.crt` (10); para que el nombre `www.oficina.lab` vaya a la IP pública, `curl --resolve`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

No hace falta: el ejercicio 15 sigue con esta red. Si quieres dejar el panel como en el 07 (en el 8443), `bash scripts/escenario.sh 12`.

## Resumen

| Pieza | Para qué |
|---|---|
| Este-oeste | Tráfico entre equipos de la misma red: no pasa por el router |
| Norte-sur | Tráfico entre zonas: pasa por el router y su firewall |
| Firewall de host con política *drop* | Microsegmentación: cada equipo, su propio segmento |
| `nft add set … flags interval` | Una lista con nombre de IPs y redes (`@admins`) |
| `ip saddr @admins tcp dport 22 accept` | Un servicio solo para quien lo necesita |
| `ssl_verify_client optional` | Pedir certificado de cliente sin cerrar la web a los demás |
| `$ssl_client_verify`, `$ssl_client_s_dn` | Si el certificado es válido y a nombre de quién |
| Autenticar / autorizar | Quién eres / qué puedes hacer |
| Proxy de acceso (ZTNA) | Una sola puerta que mira la identidad en cada petición |
| Radio de impacto | Hasta dónde llega un equipo comprometido |
