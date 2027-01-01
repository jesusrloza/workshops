# Soluciones · 10

**1.** La configuración con usuario está en [`squid-reto1.conf`](squid-reto1.conf). Cambia una sola línea del `squid.conf` del ejercicio:

```diff
-http_access allow oficina
+auth_param basic program /usr/lib/squid/basic_ncsa_auth /etc/squid/usuarios
+auth_param basic realm Proxy de la oficina
+acl con_usuario proxy_auth REQUIRED
+http_access allow oficina con_usuario
```

`basic_ncsa_auth` es un programa aparte (un *helper*): Squid le pasa el usuario y la contraseña, y él contesta si están en el archivo. El archivo lo lee el usuario `squid`, así que va con grupo `squid` y `640`:

```console
$ podman cp exercises/10-proxy/solution/squid-reto1.conf rl-router:/etc/squid/oficina.conf
$ podman exec rl-router sh -c "printf 'ana:%s\n' \"\$(openssl passwd -apr1 primavera-larga-27)\" > /etc/squid/usuarios && chown root:squid /etc/squid/usuarios && chmod 640 /etc/squid/usuarios && ls -l /etc/squid/usuarios && squid -k reconfigure -f /etc/squid/oficina.conf 2>/dev/null"
-rw-r-----    1 root     squid           42 Dec 10 20:55 /etc/squid/usuarios
$ podman exec rl-pc1 curl -sS -x http://10.10.1.254:3128 -o /dev/null -w '%{http_code}\n' http://www.ejemplo.org/
407
$ podman exec rl-pc1 curl -sS -x http://10.10.1.254:3128 -U ana:primavera-larga-27 http://www.ejemplo.org/
Bienvenido a internet
$ podman exec rl-pc1 curl -sS -x http://10.10.1.254:3128 -U ana:otra -o /dev/null -w '%{http_code}\n' http://www.ejemplo.org/
407
$ podman exec rl-router tail -n 3 /var/log/squid/access.log
1796936105.304      0 10.10.1.10 TCP_DENIED/407 3949 GET http://www.ejemplo.org/ - HIER_NONE/- text/html
1796936105.405      8 10.10.1.10 TCP_MISS/200 323 GET http://www.ejemplo.org/ ana HIER_DIRECT/198.51.100.80 text/html
1796936105.486      1 10.10.1.10 TCP_DENIED/407 4043 GET http://www.ejemplo.org/ ana HIER_NONE/- text/html
```

`407` es el `401` de los proxies: «identifícate ante mí». Ahora el registro dice `ana` en lugar de `-`. Pero ojo con *Basic*: la contraseña viaja de `pc1` al proxy en base64, que no es cifrado:

```console
$ podman exec rl-pc1 sh -c "curl -sv -x http://10.10.1.254:3128 -U ana:primavera-larga-27 -o /dev/null http://www.ejemplo.org/ 2>&1 | grep Proxy-Authorization"
> Proxy-Authorization: Basic YW5hOnByaW1hdmVyYS1sYXJnYS0yNw==
$ echo YW5hOnByaW1hdmVyYS1sYXJnYS0yNw== | base64 -d
ana:primavera-larga-27
```

Cualquiera que capture en la LAN la lee. En una empresa se usa Kerberos (`negotiate_kerberos_auth`, contra el directorio activo), que no manda la contraseña, o se identifica al usuario por quién ha iniciado sesión en el equipo, como el FSSO de FortiGate.

**2.** La CA del proxy, en el router. Su clave la lee `squid`, que es quien firma:

```console
$ podman exec rl-router sh -c 'mkdir -p /etc/squid/ssl && cd /etc/squid/ssl && openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 365 -subj "/CN=Proxy de la oficina (inspeccion TLS)" -addext basicConstraints=critical,CA:TRUE -addext keyUsage=critical,keyCertSign -keyout proxy-ca.key -out proxy-ca.crt 2>/dev/null && chown squid proxy-ca.key && chmod 600 proxy-ca.key && ls -l'
total 8
-rw-r--r--    1 root     root           672 Dec 10 20:55 proxy-ca.crt
-rw-------    1 squid    root           241 Dec 10 20:55 proxy-ca.key
$ podman exec rl-router su -s /bin/sh squid -c '/usr/lib/squid/security_file_certgen -c -s /var/cache/squid/ssl_db -M 4MB'
Initialization SSL db...
Done
```

`security_file_certgen` es el *helper* que fabrica un certificado por cada servidor y los guarda en `ssl_db`. Ahora es Squid quien abre la conexión TLS con `www.ejemplo.org`, así que es él quien tiene que fiarse de su certificado:

```console
$ podman exec rl-web cat /etc/tls/ejemplo.crt | podman exec -i rl-router sh -c 'cat >> /etc/ssl/certs/ca-certificates.crt'
$ podman cp exercises/10-proxy/solution/squid-reto2.conf rl-router:/etc/squid/oficina.conf
$ podman exec rl-router squid -k reconfigure -f /etc/squid/oficina.conf 2>/dev/null
```

[`squid-reto2.conf`](squid-reto2.conf) es el del reto 1 con estas líneas en lugar del `http_port`:

```
http_port 10.10.1.254:3128 ssl-bump tls-cert=/etc/squid/ssl/proxy-ca.crt tls-key=/etc/squid/ssl/proxy-ca.key generate-host-certificates=on
sslcrtd_program /usr/lib/squid/security_file_certgen -s /var/cache/squid/ssl_db -M 4MB
tls_outgoing_options cafile=/etc/ssl/certs/ca-certificates.crt
acl paso1 at_step SslBump1
ssl_bump peek paso1
ssl_bump bump all
```

`peek` en el primer paso lee el saludo del cliente (el nombre que pide, el SNI) sin decidir nada; `bump all` descifra todo lo demás. Antes de fiarse de la CA del proxy, `pc1` ve lo mismo que vería ante un ataque:

```console
$ podman exec rl-pc1 curl -sS -x http://10.10.1.254:3128 -U ana:primavera-larga-27 https://www.ejemplo.org/
curl: (60) SSL certificate problem: self-signed certificate in certificate chain
More details here: https://curl.se/docs/sslcerts.html

curl failed to verify the legitimacy of the server and therefore could not
establish a secure connection to it. To learn more about this situation and
how to fix it, please visit the webpage mentioned above.
```

Con la CA del proxy:

```console
$ podman exec rl-router cat /etc/squid/ssl/proxy-ca.crt | podman exec -i rl-pc1 sh -c 'cat > /root/proxy-ca.crt'
$ podman exec rl-pc1 sh -c 'curl -sS -x http://10.10.1.254:3128 -U ana:primavera-larga-27 --cacert /root/proxy-ca.crt -v https://www.ejemplo.org/ 2>&1 | grep -E "subject:|issuer:|^Bienvenido"'
*  subject: CN=www.ejemplo.org
*  issuer: CN=Proxy de la oficina (inspeccion TLS)
Bienvenido a internet
$ podman exec rl-pc1 curl -sS -x http://10.10.1.254:3128 -U ana:primavera-larga-27 --cacert /root/proxy-ca.crt -o /dev/null -w '%{http_code}\n' https://www.ejemplo.org/descargas/programa.exe
403
$ podman exec rl-router tail -n 4 /var/log/squid/access.log
1796936118.602     15 10.10.1.10 NONE_NONE/200 0 CONNECT www.ejemplo.org:443 ana HIER_DIRECT/198.51.100.80 -
1796936118.643     41 10.10.1.10 TCP_MISS/200 323 GET https://www.ejemplo.org/ ana HIER_DIRECT/198.51.100.80 text/html
1796936118.734     15 10.10.1.10 NONE_NONE/200 0 CONNECT www.ejemplo.org:443 ana HIER_DIRECT/198.51.100.80 -
1796936118.735      0 10.10.1.10 TCP_DENIED/403 3878 GET https://www.ejemplo.org/descargas/programa.exe ana HIER_NONE/- text/html
```

El certificado que recibe `pc1` dice `www.ejemplo.org`, pero lo firma el proxy. Ahora el registro tiene las URL `https://` completas y la regla de los `.exe` funciona. Es lo mismo que hace un atacante en medio, con una diferencia: los equipos se fían de esta CA porque la empresa la ha instalado. Por eso su clave es tan delicada como la de la CA del 07, y por eso no se descifra todo: la banca y la salud suelen quedar fuera (`ssl_bump splice` con una `acl` por dominio), y las aplicaciones que fijan su certificado (*pinning*) dejan de funcionar.

**3 y 4.** Los dos van en [`nginx-retos.conf`](nginx-retos.conf). `limit_req_zone` tiene que ir fuera de los `server` (el archivo se incluye dentro del bloque `http`):

```
limit_req_zone $binary_remote_addr zone=por_ip:1m rate=5r/s;
…
	location = /estado {
		stub_status;
		allow 10.10.0.0/16;
		deny all;
	}

	location / {
		limit_req zone=por_ip burst=10 nodelay;
		limit_req_status 429;
		proxy_pass http://127.0.0.1:8081;
```

```console
$ podman cp exercises/10-proxy/solution/nginx-retos.conf rl-srv:/etc/nginx/http.d/oficina.conf
$ podman exec rl-srv sh -c 'nginx -t 2>&1 | tail -1 && nginx -s reload'
nginx: configuration file /etc/nginx/nginx.conf test is successful
```

`nginx -s reload` relee la configuración sin cortar las conexiones abiertas. Primero, un `curl` por petición:

```console
$ podman exec rl-atacante sh -c 'for i in $(seq 20); do curl -sk -m 2 -o /dev/null -w "%{http_code}\n" https://198.51.100.2/; done | sort | uniq -c'
     20 200
```

Ninguno frenado: cada `curl` arranca un proceso y hace un saludo TLS, y así no se llega a 5 por segundo. Lanzados en paralelo (después de esperar a que caduque la entrada de `atacante` en el set `ritmo`):

```console
$ podman exec rl-atacante sh -c 'for i in $(seq 20); do curl -sk -m 3 -o /dev/null -w "%{http_code}\n" https://198.51.100.2/ & done; wait' | sort | uniq -c
     11 000
      9 200
```

Ahora el que frena es el router: el `ritmo` del 05 descarta las conexiones nuevas que pasan de la ráfaga (`000`: `curl` no llegó a conectar). Para probar nginx hay que meter muchas peticiones en **una** conexión, que el router ya ha dejado pasar:

```console
$ podman exec rl-atacante sh -c 'curl -sk -w "%{http_code}\n" $(for i in $(seq 30); do echo "-o /dev/null https://198.51.100.2/"; done) | sort | uniq -c'
     11 200
     19 429
$ podman exec rl-srv tail -n 1 /var/log/nginx/error.log
2026/12/10 20:56:33 [error] 134#134: *71 limiting requests, excess: 10.890 by zone "por_ip", client: 198.51.100.66, server: www.oficina.lab, request: "GET / HTTP/1.1", host: "198.51.100.2"
```

La primera petición y la ráfaga de 10 pasan; el resto, `429 Too Many Requests`. Las dos capas se complementan: el firewall cuenta conexiones y paquetes; nginx, peticiones HTTP, que es lo que hace un robot que prueba contraseñas en un formulario sin abrir conexiones nuevas.

El estado, desde la LAN y desde internet:

```console
$ podman exec rl-pc1 curl -sS https://www.oficina.lab/estado
Active connections: 1 
server accepts handled requests
 43 43 71 
Reading: 0 Writing: 1 Waiting: 0 
$ podman exec rl-web curl -sS --cacert /root/oficina-ca.crt --resolve www.oficina.lab:443:198.51.100.2 -o /dev/null -w '%{http_code}\n' https://www.oficina.lab/estado
403
```

`allow` y `deny` miran la IP de origen de la conexión, que el DNAT del router no toca: por eso nginx distingue a `web` de `pc1`. Si delante de nginx hubiera otro proxy, todas las conexiones vendrían de él y habría que mirar `X-Forwarded-For`, pero solo si viene de un proxy de confianza (`set_real_ip_from`): cualquier cliente puede escribir esa cabecera.
