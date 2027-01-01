# 10 · Proxy y proxy inverso

> **Objetivo:** poner un **proxy** (Squid) por el que tiene que pasar toda la navegación de la LAN, para saber quién visita qué y bloquear lo que no toca; ver hasta dónde llega cuando la web va cifrada. Y, del otro lado, poner un **proxy inverso** (nginx) delante de la web de `srv`, que es el único que habla con internet.

![Dos proxies en la oficina. Hacia fuera, pc1 ya no puede abrir webs de internet directamente: el firewall rechaza los puertos 80 y 443 de lan a wan, y la navegación pasa por Squid, en el router (10.10.1.254:3128), que apunta y filtra cada petición. Hacia dentro, lo que llega a la IP pública por el 80 y el 443 va, por el DNAT del 04, a nginx en srv, que termina el TLS y reenvía a la aplicación, que solo escucha en 127.0.0.1:8081](../../docs/assets/diagrams/proxy.svg)

Sigues con la red del 09. Hasta ahora el firewall decide por IP y puerto: deja salir a `pc1` al 80 de cualquier sitio, pero no sabe qué página pide. Un **proxy** trabaja una capa más arriba: recibe la petición HTTP entera, la mira y la hace él en nombre del cliente. Por eso puede apuntar la URL, bloquear un dominio o una descarga, y obligar a identificarse. Es lo que hace el filtrado web de un firewall de empresa.

El **proxy inverso** es lo mismo mirando al revés: se pone delante de los servidores, recibe lo que llega de internet y lo pasa a la aplicación. Termina el TLS, añade cabeceras de seguridad, limita el ritmo y esconde qué hay detrás.

## Antes de empezar

```console
$ bash exercises/10-proxy/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 09` reconstruye la red con IPsec entre las sedes.

## Pasos

### Paso 1 — Lo que el router no ve

`pc1` sale a internet directamente:

```console
$ podman exec rl-pc1 curl -sS http://www.ejemplo.org/
Bienvenido a internet
$ podman exec rl-router conntrack -L -p tcp --dport 80 -s 10.10.1.10
tcp      6 119 TIME_WAIT src=10.10.1.10 dst=198.51.100.80 sport=58212 dport=80 src=198.51.100.80 dst=198.51.100.2 sport=80 dport=58212 [ASSURED] mark=0 use=1
conntrack v1.4.8 (conntrack-tools): 1 flow entries have been shown.
```

```anatomia
podman exec rl-router conntrack -L -p tcp --dport 80 -s 10.10.1.10
podman exec rl-router conntrack → la tabla de conexiones del kernel, en el router
-L → lista las entradas actuales
-p tcp → solo TCP
--dport 80 → solo las que van al puerto 80
-s 10.10.1.10 → solo las que salen de esa IP de origen
```

Es todo lo que sabe el router de esa visita: IPs, puertos y estado. Qué página pidió `pc1`, o si se descargó un programa, no queda en ningún sitio. Y si mañana hay que bloquear un sitio, el firewall solo puede bloquear su IP, que puede compartir con otros mil sitios o cambiar cada día.

### Paso 2 — Squid en el router

La configuración está en [`squid.conf`](squid.conf):

```console
$ cat exercises/10-proxy/squid.conf
```

Lo importante:

- **`http_port 10.10.1.254:3128`**: escucha solo en la LAN. Un proxy que escucha en la IP pública es un **proxy abierto**: cualquiera de internet lo usaría para esconder su IP detrás de la tuya.
- **Las `acl`** dan nombre a condiciones (de dónde viene, a qué puerto va, qué dominio pide…), y las líneas **`http_access`** las combinan. Se leen de arriba abajo y gana la primera que coincide, como las reglas de un firewall. La última, `deny all`, es la política por defecto.
- **`cache deny all`**: Squid nació como caché, para ahorrar ancho de banda. Hoy casi todo va cifrado y no se puede guardar, así que aquí solo nos interesa como control.
- **`access_log`**: una línea por petición. Es el registro que pide cualquier auditoría.

Cópiala, crea la lista de dominios bloqueados (por ahora, uno de ejemplo) y arráncalo:

```console
$ podman cp exercises/10-proxy/squid.conf rl-router:/etc/squid/oficina.conf
$ podman exec -it rl-router sh
router:/# echo .apuestas.example > /etc/squid/dominios-bloqueados.txt
router:/# squid -k parse -f /etc/squid/oficina.conf 2>&1 | tail -n 2
2026/12/10 20:50:07| Processing: forwarded_for delete
2026/12/10 20:50:07| Requiring client certificates.
router:/# squid -f /etc/squid/oficina.conf
router:/# netstat -tlnp | grep 3128
tcp        0      0 10.10.1.254:3128        0.0.0.0:*               LISTEN      -
router:/# exit
```

`squid -k parse` revisa la configuración sin arrancar nada: si hay un error, lo dice con la línea. Úsalo antes de cada cambio. Ahora `pc1` pide la web **al proxy** con `-x`:

```console
$ podman exec rl-pc1 curl -sS -x http://10.10.1.254:3128 http://www.ejemplo.org/
Bienvenido a internet
$ podman exec rl-pc1 curl -sS -x http://10.10.1.254:3128 -I http://www.ejemplo.org/
HTTP/1.1 200 OK
Date: Thu, 10 Dec 2026 20:50:11 GMT
Content-Type: text/html
Accept-Ranges: bytes
Last-Modified: Thu, 10 Dec 2026 20:49:37 GMT
ETag: "6b1b1061-16"
Content-Length: 22
Cache-Status: router.oficina.lab;detail=no-cache
Via: 1.1 router.oficina.lab (squid)
Connection: keep-alive

$ podman exec rl-router tail -n 2 /var/log/squid/access.log
1796935811.867      1 10.10.1.10 TCP_MISS/200 323 GET http://www.ejemplo.org/ - HIER_DIRECT/198.51.100.80 text/html
1796935811.962      1 10.10.1.10 TCP_MISS/200 301 HEAD http://www.ejemplo.org/ - HIER_DIRECT/198.51.100.80 text/html
```

Las cabeceras `Via` y `Cache-Status` las añade Squid. Cada línea del registro dice: cuándo (segundos desde 1970), cuántos milisegundos tardó, **quién** (`10.10.1.10`), **qué pasó** (`TCP_MISS/200`: no estaba en caché y el servidor contestó 200), cuántos bytes, el método y la **URL completa**, el usuario (`-`, nadie se ha identificado) y a quién se lo pidió Squid. Compáralo con la línea de `conntrack` del paso 1.

Un dominio de la lista de bloqueo no llega ni a resolverse:

```console
$ podman exec rl-pc1 curl -sS -x http://10.10.1.254:3128 -I http://www.apuestas.example/
HTTP/1.1 403 Forbidden
Server: squid
Mime-Version: 1.0
```

Y desde internet no hay proxy:

```console
$ podman exec rl-web curl -sS -m 3 -x http://198.51.100.2:3128 http://www.ejemplo.org/
curl: (7) Failed to connect to 198.51.100.2 port 3128 after 0 ms: Could not connect to server
```

### Paso 3 — Que no haya otro camino

Un proxy que se puede saltar no sirve de nada: `pc1` todavía puede ir directo. El firewall tiene que cerrar la web de `lan` a `wan`, y dejar abierto todo lo demás (el DNS, el ping…). La casilla `lan . wan` del mapa de zonas pasa de `accept` a una cadena nueva:

```console
$ podman exec -it rl-router sh
router:/# nft add chain inet filtro lan_wan
router:/# nft add rule inet filtro lan_wan tcp dport { 80, 443 } reject with tcp reset
router:/# nft add rule inet filtro lan_wan accept
router:/# nft delete element inet filtro zonas '{ "lan" . "wan" }'
router:/# nft add element inet filtro zonas '{ "lan" . "wan" : jump lan_wan }'
router:/# nft list chain inet filtro lan_wan
table inet filtro {
	chain lan_wan {
		tcp dport { 80, 443 } reject with tcp reset
		accept
	}
}
router:/# exit
```

Un elemento de un mapa no se modifica: se borra y se vuelve a añadir. `reject with tcp reset` en lugar de `drop`: dentro de la oficina, mejor que el navegador falle al momento que no que se quede esperando.

```console
$ podman exec rl-pc1 curl -sS http://www.ejemplo.org/
curl: (7) Failed to connect to www.ejemplo.org port 80 after 1 ms: Could not connect to server
$ podman exec -it rl-pc1 sh
pc1:/# http_proxy=http://10.10.1.254:3128 curl -sS http://www.ejemplo.org/
Bienvenido a internet
pc1:/# ping -c1 -W2 198.51.100.80 | head -2
PING 198.51.100.80 (198.51.100.80) 56(84) bytes of data.
64 bytes from 198.51.100.80: icmp_seq=1 ttl=63 time=0.146 ms
pc1:/# exit
```

La variable `http_proxy` (y `https_proxy`) es cómo se configura el proxy para casi todos los programas de Linux. En un equipo de verdad iría en el perfil del usuario, junto con `no_proxy=.oficina.lab` para que lo de la oficina no pase por el proxy. ¿Y Squid? Corre en el router: sus conexiones salen por la cadena `output`, no por `forward`, así que `lan_wan` no le afecta.

> 💡 Esto es un **proxy explícito**: cada equipo sabe que hay un proxy y le habla a él. La otra opción es el **proxy transparente**: el router desvía el puerto 80 al proxy sin que el cliente lo sepa (`redirect` en nftables, `intercept` en Squid). No hay que configurar nada en los equipos, pero con HTTPS no funciona sin descifrar (paso 4).

### Paso 4 — Lo que el proxy ve con HTTPS

Para comparar, `www.ejemplo.org` necesita HTTPS y algo que descargar. Prepara internet (es `web`) y haz que `pc1` se fíe de su certificado, como si fuera de una CA pública:

```console
$ podman exec -it rl-web sh
web:/# mkdir -p /www/descargas /etc/tls
web:/# echo "MZ (no es un programa de verdad)" > /www/descargas/programa.exe
web:/# openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 90 -subj /CN=www.ejemplo.org -addext subjectAltName=DNS:www.ejemplo.org,DNS:ejemplo.org -keyout /etc/tls/ejemplo.key -out /etc/tls/ejemplo.crt 2>/dev/null
web:/# exit
$ podman exec -d rl-web socat openssl-listen:443,reuseaddr,fork,cert=/etc/tls/ejemplo.crt,key=/etc/tls/ejemplo.key,verify=0 tcp:127.0.0.1:80
5e6d17b52790cf435d7698d91ee59c3f7256944863074d04adf16d76e01927eb
$ podman exec rl-web cat /etc/tls/ejemplo.crt | podman exec -i rl-pc1 sh -c 'cat >> /etc/ssl/certs/ca-certificates.crt'
```

La configuración de Squid ya tiene una regla para los ejecutables: `acl ejecutables urlpath_regex -i \.exe$`. Pide el mismo archivo por HTTP y por HTTPS:

```console
$ podman exec -it rl-pc1 sh
pc1:/# curl -sS -x http://10.10.1.254:3128 -o /dev/null -w '%{http_code}\n' http://www.ejemplo.org/descargas/programa.exe
403
pc1:/# curl -sS -x http://10.10.1.254:3128 -o /dev/null -w '%{http_code}\n' https://www.ejemplo.org/descargas/programa.exe
200
pc1:/# exit
$ podman exec rl-router tail -n 2 /var/log/squid/access.log
1796935831.950      0 10.10.1.10 TCP_DENIED/403 3919 GET http://www.ejemplo.org/descargas/programa.exe - HIER_NONE/- text/html
1796935832.076     59 10.10.1.10 TCP_TUNNEL/200 1769 CONNECT www.ejemplo.org:443 - HIER_DIRECT/198.51.100.80 -
```

Por HTTP, Squid ve la URL y la bloquea. Por HTTPS, el cliente solo le dice **`CONNECT www.ejemplo.org:443`**: «ábreme un túnel con este servidor». Squid abre el túnel (`TCP_TUNNEL`) y a partir de ahí solo pasan bytes cifrados entre `pc1` y `web`. Del túnel, el proxy sabe el **nombre** y el puerto, y nada más: ni la ruta, ni el archivo, ni lo que hay dentro.

Por eso las reglas por **dominio** (`dstdomain`) funcionan igual con HTTPS, y las de URL no. Bloquea un momento todo `ejemplo.org`. `squid -k reconfigure` relee la configuración (y la lista) sin cortar las conexiones:

```console
$ podman exec -it rl-router sh
router:/# echo .ejemplo.org >> /etc/squid/dominios-bloqueados.txt
router:/# squid -k reconfigure -f /etc/squid/oficina.conf
2026/12/10 20:50:37| Processing Configuration File: /etc/squid/oficina.conf (depth 0)
2026/12/10 20:50:37| Current Directory is /
router:/# exit
$ podman exec rl-pc1 curl -sS -x http://10.10.1.254:3128 -o /dev/null -w '%{http_code}\n' http://ejemplo.org/
403
$ podman exec rl-pc1 curl -sS -x http://10.10.1.254:3128 -o /dev/null https://www.ejemplo.org/
curl: (56) CONNECT tunnel failed, response 403
$ podman exec rl-router tail -n 2 /var/log/squid/access.log
1796935838.850      0 10.10.1.10 TCP_DENIED/403 3839 GET http://ejemplo.org/ - HIER_NONE/- text/html
1796935838.918      0 10.10.1.10 TCP_DENIED/403 3839 CONNECT www.ejemplo.org:443 - HIER_NONE/- text/html
```

El punto delante (`.ejemplo.org`) incluye el dominio y todos sus subdominios. Quítalo para seguir:

```console
$ podman exec rl-router sh -c "sed -i '/^\.ejemplo\.org$/d' /etc/squid/dominios-bloqueados.txt && squid -k reconfigure -f /etc/squid/oficina.conf"
2026/12/10 20:50:39| Processing Configuration File: /etc/squid/oficina.conf (depth 0)
2026/12/10 20:50:39| Current Directory is /
$ podman exec rl-pc1 curl -sS -x http://10.10.1.254:3128 https://www.ejemplo.org/
Bienvenido a internet
```

```anatomia
podman exec rl-router sh -c "sed -i '/^\.ejemplo\.org$/d' /etc/squid/dominios-bloqueados.txt && squid -k reconfigure -f /etc/squid/oficina.conf"
podman exec rl-router sh -c → shell en el router para encadenar con `&&`
sed -i '/^\.ejemplo\.org$/d' → edita en su sitio: borra (`d`) la línea que es exactamente `.ejemplo.org` (los `\.` son puntos literales)
/etc/squid/dominios-bloqueados.txt → la lista de dominios bloqueados
&& squid -k reconfigure → solo si lo anterior salió bien, avisa a Squid de que relea su configuración sin parar
-f /etc/squid/oficina.conf → indica qué archivo de configuración usar
```

Para ver la URL dentro de HTTPS, el proxy tiene que **descifrar**: hacerse pasar por el servidor ante el cliente, con certificados que fabrica al vuelo y firma con su propia CA. Solo funciona si los equipos se fían de esa CA. Es el reto 2.

> 🛡️ **En FortiGate:** los perfiles de *SSL/SSH Inspection* son exactamente estos dos casos. Con ***certificate-inspection*** el FortiGate solo mira el nombre del servidor (el SNI del saludo TLS y el certificado), como Squid con `CONNECT`: sirve para filtrar por dominio o categoría, no por URL ni para el antivirus. Con ***deep-inspection*** descifra, con su CA (*Fortinet_CA_SSL*), que hay que instalar en todos los equipos. El filtrado web (*Web Filter*) por categorías de FortiGuard es una `dstdomain` gigante que mantiene Fortinet.

### Paso 5 — nginx delante de la web de `srv`

Hoy, lo que llega a la IP pública por el 80 lo contesta directamente el `httpd` de `srv`, y el 443 un `socat` (07):

```console
$ podman exec rl-srv sh -c "netstat -tlnp | grep -E ':(80|443) '"
tcp        0      0 0.0.0.0:443             0.0.0.0:*               LISTEN      52/socat
tcp        0      0 :::80                   :::*                    LISTEN      9/httpd
$ podman exec rl-web curl -sSI http://198.51.100.2/ | head -3
HTTP/1.1 200 OK
Date: Thu, 10 Dec 2026 20:50:47 GMT
Connection: close
```

La aplicación da la cara a internet. Vas a poner nginx delante: escuchará el 80 y el 443, y la aplicación pasará a escuchar solo en `127.0.0.1:8081`, donde nadie de fuera llega. La configuración está en [`oficina-nginx.conf`](oficina-nginx.conf):

- El **`server` del 80** solo contesta con una redirección (`301`) a HTTPS.
- El **`server` del 443** termina el TLS con el certificado del 07 y solo admite TLS 1.2 y 1.3.
- **`add_header`** añade cabeceras de seguridad que la aplicación no pone: **HSTS** (el navegador ya no intentará HTTP durante un año), `nosniff` y `DENY` (no se puede meter la página en un marco de otra web).
- **`proxy_pass`** reenvía a la aplicación. Con `proxy_set_header`, la aplicación sigue sabiendo el nombre que se pidió y la IP real del cliente (`X-Forwarded-For`), porque para ella todas las conexiones vienen de `127.0.0.1`.

```console
$ podman cp exercises/10-proxy/oficina-nginx.conf rl-srv:/etc/nginx/http.d/oficina.conf
$ podman exec -it rl-srv sh
srv:/# rm /etc/nginx/http.d/default.conf
srv:/# nginx -t
nginx: the configuration file /etc/nginx/nginx.conf syntax is ok
nginx: configuration file /etc/nginx/nginx.conf test is successful
srv:/# pkill -f '^socat openssl-listen:443,'
srv:/# pkill -f '^httpd -p 80 '
srv:/# httpd -p 127.0.0.1:8081 -h /www
srv:/# nginx
srv:/# netstat -tlnp | grep -E ':(80|443|8081) '
tcp        0      0 0.0.0.0:80              0.0.0.0:*               LISTEN      75/nginx: master pr
tcp        0      0 0.0.0.0:443             0.0.0.0:*               LISTEN      75/nginx: master pr
tcp        0      0 127.0.0.1:8081          0.0.0.0:*               LISTEN      73/httpd
srv:/# exit
```

`nginx -t` es el `squid -k parse` de nginx. El `^` de los `pkill -f` ancla el patrón al principio de la línea de comandos: sin él, `pkill` también mataría cualquier proceso que lleve ese texto en la suya, como el `sh -c` que lo lanza. El panel con mTLS del 07 (el `socat` del 8443) sigue igual.

### Paso 6 — Probar desde internet

```console
$ podman exec rl-web curl -sSI http://198.51.100.2/ | head -3
HTTP/1.1 301 Moved Permanently
Server: nginx
Date: Thu, 10 Dec 2026 20:50:56 GMT
$ podman exec rl-pc2 cat /root/ca/ca.crt | podman exec -i rl-web sh -c 'cat > /root/oficina-ca.crt'
$ podman exec rl-web curl -sS -i --cacert /root/oficina-ca.crt --resolve www.oficina.lab:443:198.51.100.2 https://www.oficina.lab/
HTTP/1.1 200 OK
Server: nginx
Date: Thu, 10 Dec 2026 20:50:56 GMT
Content-Type: text/html
Content-Length: 15
Connection: keep-alive
Accept-Ranges: bytes
Last-Modified: Thu, 10 Dec 2026 20:49:35 GMT
ETag: "6b1b105f-f"
Strict-Transport-Security: max-age=31536000
X-Content-Type-Options: nosniff
X-Frame-Options: DENY

Hola desde srv
$ podman exec rl-srv tail -n 2 /var/log/nginx/access.log
198.51.100.80 - - [10/Dec/2026:20:50:56 +0000] "HEAD / HTTP/1.1" 301 0 "-" "curl/8.14.1" "-"
198.51.100.80 - - [10/Dec/2026:20:50:56 +0000] "GET / HTTP/1.1" 200 15 "-" "curl/8.14.1" "-"
```

```anatomia
podman exec rl-web curl -sS -i --cacert /root/oficina-ca.crt --resolve www.oficina.lab:443:198.51.100.2 https://www.oficina.lab/
podman exec rl-web curl → petición desde `rl-web`
-sS → sin barra de progreso, pero mostrando los errores
-i → incluye las cabeceras de la respuesta en la salida
--cacert /root/oficina-ca.crt → confía en esta CA propia para validar el certificado
--resolve www.oficina.lab:443:198.51.100.2 → fuerza que ese nombre y puerto se resuelvan a esa IP, sin DNS
https://www.oficina.lab/ → la URL; el nombre coincide con el del certificado
```

`--resolve` hace que `www.oficina.lab` apunte a la IP pública, como haría el DNS público de la oficina (07). El contenido sigue siendo el de la aplicación, pero las cabeceras ya no: `Server: nginx` sin versión (`server_tokens off`, que ya trae el `nginx.conf` de Alpine) y las tres de seguridad. El registro de nginx tiene la IP real de `web`, porque el DNAT del router cambia el destino, no el origen.

Lo mismo ve un atacante:

```console
$ podman exec rl-atacante nmap -sV -p 80,443 198.51.100.2 | grep -E '^PORT|/tcp'
PORT    STATE SERVICE  VERSION
80/tcp  open  http     nginx
443/tcp open  ssl/http nginx
```

Desde la LAN, `www.oficina.lab` resuelve a `10.10.2.10` y `pc1` llega directo (la casilla `lan . dmz`), sin pasar por Squid:

```console
$ podman exec rl-pc1 curl -sS https://www.oficina.lab/
Hola desde srv
$ podman exec rl-srv tail -n 1 /var/log/nginx/access.log
10.10.1.10 - - [10/Dec/2026:20:50:56 +0000] "GET / HTTP/1.1" 200 15 "-" "curl/8.14.1" "-"
```

> ⚠️ El proxy es un equipo más, con sus propios permisos: Squid sale desde el router, que llega a la DMZ, a la sede 2 y a internet. Con `curl -x … https://www.oficina.lab/`, `pc1` llegaría a `srv` **a través de Squid**, y el firewall solo vería una conexión del router. Aquí da igual, porque `pc1` ya tiene permiso. Pero si una zona sin acceso a la DMZ pudiera usar el proxy, el proxy le abriría la puerta. Limita también adónde va (`acl … dst`) y no le des a nadie más permisos de los que tiene sin él.

### Proxy y proxy inverso, en FortiGate

| | Aquí | En FortiGate |
|---|---|---|
| Proxy explícito | Squid en el 3128 de la LAN | *Explicit Web Proxy*, activado por interfaz (por defecto en el 8080) |
| Sin configurar los equipos | Proxy transparente (`intercept`) | *Transparent proxy*: una política normal con inspección *proxy-based* |
| Bloquear dominios | `acl … dstdomain` | *Web Filter*: categorías de FortiGuard y *URL Filter* |
| Mirar dentro de HTTPS | `ssl_bump` con una CA propia (reto 2) | *deep-inspection*, con la CA del FortiGate en los equipos |
| Solo el nombre del servidor | `CONNECT` (y el SNI) | *certificate-inspection* |
| Pedir usuario | `auth_param` (reto 1) | Autenticación en la política, contra LDAP o FSSO |
| Proxy inverso | nginx | *Virtual Server* (con *SSL offloading*) o FortiWeb |

## Verifica

```console
$ bash exercises/10-proxy/check.sh
```

Comprueba que Squid escucha solo en la LAN, que `pc1` navega por él y ya no puede ir directo (pero sí hace ping), que bloquea los `.exe` por HTTP y lo apunta en el registro, que la aplicación de `srv` solo escucha en `127.0.0.1`, y que nginx redirige a HTTPS, sirve la web verificada desde internet con HSTS y no dice su versión.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐⭐ Que el proxy pida usuario y contraseña, y que el registro diga quién pidió cada URL. Crea el usuario `ana`.
2. ⭐⭐⭐ Haz que Squid descifre el HTTPS de la LAN para que la regla de los `.exe` funcione también con `https://`. ¿Qué ve `pc1` antes de fiarse de la CA del proxy? ¿Quién firma el certificado de `www.ejemplo.org` después?
3. ⭐⭐ Que nginx no deje a una IP hacer más de 5 peticiones por segundo (con una ráfaga de 10), y compruébalo desde `atacante`. ¿Por qué no puedes probarlo abriendo una conexión por petición?
4. ⭐ Publica el estado de nginx en `/estado`, pero solo para la red de la oficina. Compruébalo desde `pc1` y desde `web`.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `auth_param basic program` con `/usr/lib/squid/basic_ncsa_auth`, que lee un archivo `usuario:hash`. `openssl passwd -apr1` hace el hash. En `curl`, `-U usuario:contraseña` es para el proxy.
- **2.** `ssl-bump` en `http_port`, `sslcrtd_program` con `security_file_certgen`, y las líneas `ssl_bump`. Squid también tiene que fiarse del certificado de `www.ejemplo.org`, porque ahora es él quien lo verifica.
- **3.** `limit_req_zone` (fuera de los `server`) y `limit_req` en el `location`. Mira la cadena `wan_dmz` del router (05).
- **4.** `stub_status`, `allow` y `deny`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `acl con_usuario proxy_auth REQUIRED` y `http_access allow oficina con_usuario` en lugar de `allow oficina`. El archivo de usuarios, `root:squid` y `640`. Sin usuario, el proxy contesta `407`.
- **2.** Una CA nueva en el router (`basicConstraints=critical,CA:TRUE`), su clave legible por `squid`; `security_file_certgen -c -s /var/cache/squid/ssl_db -M 4MB` como `squid`; `ssl_bump peek` en el paso 1 y `bump all`; `tls_outgoing_options cafile=…`. En `pc1`, `--cacert` con la CA del proxy.
- **3.** `limit_req_zone $binary_remote_addr zone=por_ip:1m rate=5r/s;`, `limit_req zone=por_ip burst=10 nodelay;` y `limit_req_status 429;`. Un `curl` por petición no llega a 5 por segundo (cada uno arranca un proceso y un saludo TLS), y si los lanzas en paralelo, el `ritmo` del router (05) corta las conexiones antes de que lleguen a nginx. Haz muchas peticiones en una sola conexión: un `curl` con muchas URL.
- **4.** `location = /estado { stub_status; allow 10.10.0.0/16; deny all; }`. Funciona porque el DNAT conserva la IP de origen.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Nada que limpiar: el ejercicio 11 parte de esta red. Si la apagas o reinicias, `bash scripts/escenario.sh 10` la reconstruye (sin los retos).

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `squid -k parse -f ARCHIVO` | Revisar la configuración de Squid sin arrancarlo |
| `squid -f ARCHIVO` / `squid -k reconfigure -f ARCHIVO` | Arrancar Squid / releer la configuración |
| `curl -x http://PROXY:3128 URL` o `http_proxy=… curl URL` | Navegar a través de un proxy |
| `tail /var/log/squid/access.log` | Quién pidió qué, y qué hizo el proxy |
| `nft delete element …` + `nft add element …` | Cambiar una casilla de un mapa |
| `nginx -t` / `nginx -s reload` | Revisar la configuración de nginx / recargarla |
| `proxy_pass http://127.0.0.1:8081` | Reenviar a la aplicación (proxy inverso) |
| `pkill -f '^patrón'` | Parar un proceso por su línea de comandos, sin llevarse por delante otros |
