# 10 · HTTP y TLS: la web, en claro y cifrada

> **Objetivo:** ver cómo es por dentro una petición HTTP (hasta escribirla a mano), comprobar con una captura que todo lo que viaja por HTTP, contraseñas incluidas, lo puede leer cualquiera en el camino, y cifrarlo con TLS: crear un certificado, servir HTTPS y entender qué comprueba el cliente antes de fiarse.

![HTTP y TLS: la petición de pc1 cruza el router; por el puerto 80 se lee todo, por el 443 solo se ve el nombre del sitio y el resto va cifrado](../../docs/assets/diagrams/tls.svg)

Sigues con la oficina del 09: `srv` sirve su web en el puerto 80 desde el ejercicio 06, y `pc1` ya resuelve `www.oficina.lab`. Es el último ejercicio del bloque 2.

## Antes de empezar

```console
$ bash exercises/10-http-tls/check.sh --pre
```

Si apagaste los equipos o reiniciaste, la pista te dirá cómo reconstruir la oficina con `bash scripts/escenario.sh 09`.

## Pasos

### Paso 1 — Una petición HTTP, por dentro

Con `-v`, `curl` enseña la conversación entera. `>` es lo que envía, `<` lo que recibe y `*` sus notas:

```console
$ podman exec rl-pc1 curl -sv http://www.oficina.lab/
* Host www.oficina.lab:80 was resolved.
* IPv6: (none)
* IPv4: 10.10.2.10
*   Trying 10.10.2.10:80...
* Connected to www.oficina.lab (10.10.2.10) port 80
* using HTTP/1.x
> GET / HTTP/1.1
> Host: www.oficina.lab
> User-Agent: curl/8.14.1
> Accept: */*
>
* Request completely sent off
< HTTP/1.1 200 OK
< Date: Tue, 08 Dec 2026 00:57:16 GMT
< Connection: close
< Content-type: text/html
< Accept-Ranges: bytes
< Last-Modified: Tue, 08 Dec 2026 00:57:07 GMT
< ETag: "6b1755e3-f"
< Content-Length: 15
<
{ [15 bytes data]
Hola desde srv
* shutting down connection #0
```

Reconoces las capas de los ejercicios anteriores: primero el DNS (`was resolved`), luego la conexión TCP al puerto 80 (`Connected`), y por fin HTTP:

- **La petición**: un **método** (`GET`: dame), una **ruta** (`/`) y la versión. Después, las **cabeceras**, una por línea: `Host` dice qué web quieres (un mismo servidor puede tener muchas), `User-Agent` qué programa eres. Una línea vacía cierra la petición.
- **La respuesta**: un **código de estado** (`200 OK`), sus cabeceras (`Content-Length`: el cuerpo mide 15 bytes) y, tras otra línea vacía, el **cuerpo**: la página.

Los códigos de estado se agrupan por la primera cifra: `2xx` bien, `3xx` ve a otro sitio, `4xx` el error es tuyo, `5xx` el error es del servidor. Con `-i` ves las cabeceras de la respuesta junto al cuerpo:

```console
$ podman exec rl-pc1 curl -si http://www.oficina.lab/noexiste
HTTP/1.1 404 Not Found
Date: Tue, 08 Dec 2026 00:57:16 GMT
Connection: close
Content-type: text/html

<HTML><HEAD><TITLE>404 Not Found</TITLE></HEAD>
<BODY><H1>404 Not Found</H1>
The requested URL was not found
</BODY></HTML>
```

### Paso 2 — HTTP a mano

HTTP/1.1 es texto. No necesitas un navegador: basta abrir una conexión TCP con `nc` y escribir la petición. Cada línea acaba en `\r\n` (retorno de carro y salto de línea), y la línea vacía final dice "he terminado":

```console
$ podman exec rl-pc1 sh -c 'printf "GET / HTTP/1.1\r\nHost: www.oficina.lab\r\nConnection: close\r\n\r\n" | nc www.oficina.lab 80'
HTTP/1.1 200 OK
Date: Tue, 08 Dec 2026 00:57:16 GMT
Connection: close
Content-type: text/html
Accept-Ranges: bytes
Last-Modified: Tue, 08 Dec 2026 00:57:07 GMT
ETag: "6b1755e3-f"
Content-Length: 15

Hola desde srv
```

Lo mismo que hizo `curl`. `Connection: close` le pide al servidor que cierre al terminar (si no, `nc` se quedaría esperando).

### Paso 3 — Lo que ve cualquiera en el camino

Captura en la `dmz` del router mientras `pc1` envía un formulario de acceso con su usuario y su contraseña (`-d` hace un `POST` con esos datos):

```console
$ podman exec -d rl-router tcpdump -U -ni dmz -c 10 -w /tmp/http.pcap tcp port 80
$ podman exec rl-pc1 curl -s -d 'usuario=ana&clave=Secreto123' http://www.oficina.lab/login
<HTML><HEAD><TITLE>501 Not Implemented</TITLE></HEAD>
<BODY><H1>501 Not Implemented</H1>
The requested method is not recognized
</BODY></HTML>
```

El servidor de `srv` es muy sencillo y no sabe procesar formularios (`501`), pero da igual: la contraseña ya ha viajado. `tshark` puede **seguir** una conexión TCP y mostrarla como texto, juntando sus paquetes:

```console
$ podman exec rl-router tshark -r /tmp/http.pcap -q -z follow,tcp,ascii,0

===================================================================
Follow: tcp,ascii
Filter: tcp.stream eq 0
Node 0: 10.10.1.10:58166
Node 1: 10.10.2.10:80
182
POST /login HTTP/1.1
Host: www.oficina.lab
User-Agent: curl/8.14.1
Accept: */*
Content-Length: 28
Content-Type: application/x-www-form-urlencoded

usuario=ana&clave=Secreto123
	256
HTTP/1.1 501 Not Implemented
Date: Tue, 08 Dec 2026 00:57:17 GMT
Connection: close
Content-type: text/html

<HTML><HEAD><TITLE>501 Not Implemented</TITLE></HEAD>
<BODY><H1>501 Not Implemented</H1>
The requested method is not recognized
</BODY></HTML>

===================================================================
```

```anatomia
tshark -r /tmp/http.pcap -q -z follow,tcp,ascii,0
-r /tmp/http.pcap            → lee una captura guardada
-q                           → sin la lista de paquetes
-z follow,tcp,ascii,0        → sigue la conexión TCP número 0 (la primera) y muéstrala como texto
```

Usuario y contraseña, legibles. Lo vería el router, cualquier equipo que capture en esa red (la wifi de una cafetería) y cualquier operador entre `pc1` y el servidor.

### Paso 4 — Un certificado

**TLS** es la capa que cifra la conexión antes de que HTTP hable (HTTP sobre TLS es **HTTPS**, puerto **443**). Cifrar no basta: también hay que saber **con quién** hablas, o podrías estar cifrando tu contraseña para un impostor. Para eso el servidor presenta un **certificado**: un documento que dice "esta clave pública pertenece a `www.oficina.lab`", firmado por alguien.

Créalo en `srv` con `openssl`:

```console
$ podman exec rl-srv mkdir /etc/tls
$ podman exec rl-srv openssl req -x509 -newkey rsa:2048 -nodes -days 30 -quiet -subj /CN=www.oficina.lab -addext subjectAltName=DNS:www.oficina.lab,DNS:srv.oficina.lab -keyout /etc/tls/www.key -out /etc/tls/www.crt
-----
$ podman exec rl-srv ls -l /etc/tls
total 8
-rw-r--r--    1 root     root          1192 Dec  8 00:57 www.crt
-rw-------    1 root     root          1708 Dec  8 00:57 www.key
```

```anatomia
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -quiet -subj /CN=www.oficina.lab -addext subjectAltName=DNS:www.oficina.lab,DNS:srv.oficina.lab -keyout /etc/tls/www.key -out /etc/tls/www.crt
req -x509                    → crea directamente un certificado (no una solicitud para que lo firme otro)
-newkey rsa:2048             → con una pareja de claves nueva, RSA de 2048 bits
-nodes                       → sin contraseña en la clave privada (el servidor tiene que poder leerla solo)
-days 30                     → válido 30 días
-quiet                       → sin la barra de progreso
-subj /CN=www.oficina.lab    → el titular (Common Name)
-addext subjectAltName=DNS:www.oficina.lab,DNS:srv.oficina.lab → los nombres para los que vale: esto es lo que comprueban los clientes
-keyout /etc/tls/www.key     → la clave privada: secreta, solo para el servidor
-out /etc/tls/www.crt        → el certificado: público, se lo enseña a todo el que se conecte
```

Fíjate en los permisos: la clave (`www.key`) solo la lee `root`. Si alguien la roba, puede hacerse pasar por el servidor. Mira qué dice el certificado:

```console
$ podman exec rl-srv openssl x509 -in /etc/tls/www.crt -noout -subject -issuer -dates -ext subjectAltName
subject=CN=www.oficina.lab
issuer=CN=www.oficina.lab
notBefore=Dec  8 00:57:19 2026 GMT
notAfter=Jan  7 00:57:19 2027 GMT
X509v3 Subject Alternative Name:
    DNS:www.oficina.lab, DNS:srv.oficina.lab
```

- `subject`: de quién es. `issuer`: quién lo firma. Aquí son el mismo: es un certificado **autofirmado**, que se avala a sí mismo.
- `notBefore` / `notAfter`: cuándo es válido.
- `Subject Alternative Name` (SAN): los nombres para los que vale. Los clientes de hoy miran esta lista, no el `CN`.

### Paso 5 — HTTPS en `srv`

El servidor web de `srv` no sabe TLS, pero no hace falta tocarlo: `socat` puede atender en el 443, hacer la parte TLS y pasar la petición ya descifrada al puerto 80 del propio equipo. Es lo que hacen muchas instalaciones reales con un proxy delante (nginx, HAProxy, un balanceador): se llama **terminar TLS**.

```console
$ podman exec -d rl-srv socat openssl-listen:443,reuseaddr,fork,cert=/etc/tls/www.crt,key=/etc/tls/www.key,verify=0 tcp:127.0.0.1:80
$ podman exec rl-srv ss -tlnp sport = :443
State  Recv-Q Send-Q Local Address:Port Peer Address:PortProcess
LISTEN 0      5            0.0.0.0:443       0.0.0.0:*    users:(("socat",pid=26,fd=6))
```

```anatomia
socat openssl-listen:443,reuseaddr,fork,cert=/etc/tls/www.crt,key=/etc/tls/www.key,verify=0 tcp:127.0.0.1:80
openssl-listen:443           → escucha en el 443 y habla TLS con quien se conecte
reuseaddr                    → poder reiniciarlo sin esperar a que se liberen las conexiones TIME-WAIT
fork                         → un proceso por conexión, para atender a varios clientes
cert=/etc/tls/www.crt        → el certificado que presenta…
key=/etc/tls/www.key         → …y su clave privada
verify=0                     → no pide certificado a los clientes
tcp:127.0.0.1:80             → lo descifrado, al servidor web del propio equipo
```

### Paso 6 — La primera conexión: ¿de quién es este certificado?

```console
$ podman exec rl-pc1 curl -sS https://www.oficina.lab/
curl: (60) SSL certificate problem: self-signed certificate
More details here: https://curl.se/docs/sslcerts.html

curl failed to verify the legitimacy of the server and therefore could not
establish a secure connection to it. To learn more about this situation and
how to fix it, please visit the webpage mentioned above.
```

`curl` se niega: el certificado se avala a sí mismo, y cualquiera puede fabricarse uno que diga `www.oficina.lab`. `openssl s_client` es el `nc` de TLS: hace la negociación y te cuenta qué ha visto:

```console
$ podman exec rl-pc1 sh -c 'openssl s_client -connect www.oficina.lab:443 -brief </dev/null'
Connecting to 10.10.2.10
depth=0 CN=www.oficina.lab
verify error:num=18:self-signed certificate
CONNECTION ESTABLISHED
Protocol version: TLSv1.3
Ciphersuite: TLS_AES_256_GCM_SHA384
Peer certificate: CN=www.oficina.lab
Hash used: SHA256
Signature type: rsa_pss_rsae_sha256
Verification error: self-signed certificate
Peer Temp Key: ECDH, prime256v1, 256 bits
DONE
```

La conexión cifrada funciona (TLS 1.3, cifrado AES de 256 bits), pero la **verificación** falla. Con `-k`, `curl` se salta la verificación:

```console
$ podman exec rl-pc1 curl -sk https://www.oficina.lab/
Hola desde srv
```

> ⚠️ `-k` (y su primo, el "Aceptar el riesgo y continuar" del navegador) cifra la conexión… con quien sea que esté al otro lado. Contra un intermediario no protege nada. Úsalo solo para diagnosticar, nunca como solución.

### Paso 7 — Lo que ve ahora el camino

Repite la captura del paso 3, ahora por el 443:

```console
$ podman exec -d rl-router tcpdump -U -ni dmz -c 20 -w /tmp/https.pcap tcp port 443
$ podman exec rl-pc1 curl -sk -d 'usuario=ana&clave=Secreto123' https://www.oficina.lab/login
<HTML><HEAD><TITLE>501 Not Implemented</TITLE></HEAD>
<BODY><H1>501 Not Implemented</H1>
The requested method is not recognized
</BODY></HTML>
$ podman exec rl-router tshark -r /tmp/https.pcap -Y tls
    4   0.006409   10.10.1.10 → 10.10.2.10   TLSv1.2 1632 Client Hello (SNI=www.oficina.lab)
    6   0.006814   10.10.2.10 → 10.10.1.10   TLSv1.3 165 Hello Retry Request, Change Cipher Spec
    8   0.007193   10.10.1.10 → 10.10.2.10   TLSv1.3 589 Change Cipher Spec, Client Hello (SNI=www.oficina.lab)
    9   0.009615   10.10.2.10 → 10.10.1.10   TLSv1.3 1488 Server Hello, Application Data, Application Data, Application Data, Application Data
   11   0.010998   10.10.1.10 → 10.10.2.10   TLSv1.3 140 Application Data
   12   0.011108   10.10.1.10 → 10.10.2.10   TLSv1.3 270 Application Data
   13   0.011115   10.10.2.10 → 10.10.1.10   TLSv1.3 321 Application Data
   15   0.051314   10.10.2.10 → 10.10.1.10   TLSv1.3 623 Application Data, Application Data, Application Data
   17   0.051697   10.10.1.10 → 10.10.2.10   TLSv1.3 90 Application Data
$ podman exec rl-router sh -c 'tshark -r /tmp/https.pcap -q -z follow,tcp,ascii,0 | head -9'

===================================================================
Follow: tcp,ascii
Filter: tcp.stream eq 0
Node 0: 10.10.1.10:42158
Node 1: 10.10.2.10:443
1566
.............
V\.;...N1.Y.....h...V...9#..m ..<L.....-.....h.;..5...0s..o....<.......,.0.........+./...$.(.k.#.'.g.
```

El `-Y tls` filtra la captura para ver solo los mensajes TLS:

- **Client Hello**: `pc1` saluda y propone cómo cifrar. Va en claro, y lleva el **SNI** (*Server Name Indication*): el nombre de la web que quiere, para que un servidor con muchas webs sepa qué certificado presentar.
- **Hello Retry Request**: el servidor pide a `pc1` otra forma de acordar la clave; es parte normal de la negociación y no siempre aparece.
- **Server Hello**: el servidor elige. Desde aquí, todo es **Application Data**: cifrado, incluido el certificado.

Ni la ruta, ni las cabeceras, ni la contraseña: solo bytes sin sentido. Lo que sigue viendo el camino es quién habla con quién (IPs y puertos), cuánto y cuándo, y el nombre del sitio (el SNI, y antes la consulta DNS del ejercicio 09).

### Paso 8 — Fiarse del certificado

Para que `pc1` se fíe sin `-k`, dale una copia del certificado y dile que confíe en él. Copia de `srv` a `pc1` a través de tu máquina:

```console
$ podman exec rl-srv cat /etc/tls/www.crt | podman exec -i rl-pc1 sh -c "cat > /root/www.crt"
$ podman exec rl-pc1 curl -sS --cacert /root/www.crt https://www.oficina.lab/
Hola desde srv
$ podman exec rl-pc1 curl -sS --cacert /root/www.crt https://srv.oficina.lab/
Hola desde srv
$ podman exec rl-pc1 curl -sS --cacert /root/www.crt https://10.10.2.10/
curl: (60) SSL: no alternative certificate subject name matches target ipv4 address '10.10.2.10'
More details here: https://curl.se/docs/sslcerts.html

curl failed to verify the legitimacy of the server and therefore could not
establish a secure connection to it. To learn more about this situation and
how to fix it, please visit the webpage mentioned above.
```

Con el certificado de confianza, `curl` comprueba tres cosas, y las tres tienen que cuadrar:

1. **La firma**: el certificado está firmado por alguien de confianza (aquí, por sí mismo, y tú has dicho que te fías de él).
2. **Las fechas**: está dentro de su periodo de validez.
3. **El nombre**: lo que has escrito en la URL está en el SAN. `www` y `srv` sí; la IP `10.10.2.10`, no, aunque sea el mismo servidor con el mismo certificado.

En internet no se copia el certificado de cada web: los sistemas traen una lista de **autoridades de certificación** (CA) de confianza, y las webs presentan certificados firmados por una de ellas. El reto 3 monta una CA propia, como hacen muchas empresas para su red interna.

> 🛡️ **En seguridad:** HTTPS protege el contenido, no los metadatos: IPs, nombres (DNS y SNI), horarios y tamaños siguen a la vista, y bastan para saber mucho de alguien. Y un aviso de certificado no es un trámite: es exactamente lo que verías si alguien (como el servidor DHCP falso del 08) estuviera en medio de tu conexión.

## Verifica

Deja `srv` sirviendo HTTPS con su certificado y `pc1` fiándose de él:

```console
$ bash exercises/10-http-tls/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Con `nc`, pide a `srv` una página que no existe, y luego pide `/` con el método `HEAD` en lugar de `GET`. ¿Qué cambia en la respuesta?
2. ⭐⭐ Publica también el HTTPS de `srv` hacia internet, como hiciste con el puerto 80 en el ejercicio 07, y compruébalo desde `web` verificando el certificado.
3. ⭐⭐⭐ Monta tu propia **autoridad de certificación**: crea una CA, firma con ella un certificado nuevo para `www.oficina.lab`, ponlo en `socat` y haz que `pc1` confíe en la CA, no en el certificado. Al terminar, vuelve a dejar `socat` con `www.crt`.
4. ⭐⭐ Captura en la `lan` del router mientras `pc1` descarga `https://www.oficina.lab/secreto/nomina.pdf`. ¿Puedes saber qué web visitó? ¿Y qué archivo?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Cambia la ruta y el método en la primera línea de la petición del paso 2.
- **2.** Una regla `dnat` más en la cadena `prerouting` de la tabla `nat` del router. Desde `web`, el nombre `www.oficina.lab` no resuelve a la IP pública: mira la opción `--resolve` de `curl`. Y `web` también necesita el certificado.
- **3.** Tres pasos con `openssl`: un `req -x509` para la CA, un `req` sin `-x509` para la solicitud (CSR) del servidor, y un `x509 -req … -CA … -CAkey …` para firmarla. El SAN se pasa a la firma con `-extfile`.
- **4.** `tshark -Y tls.handshake.type==1` muestra solo los Client Hello; con `-T fields -e tls.handshake.extensions_server_name` sacas el SNI.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `printf "GET /noexiste HTTP/1.1\r\nHost: www.oficina.lab\r\nConnection: close\r\n\r\n" | nc www.oficina.lab 80` da `404`. Con `HEAD /`, el estándar dice: las mismas cabeceras que con `GET`, pero sin cuerpo. ¿Lo cumple este servidor?
- **2.** `nft add rule ip nat prerouting iifname wan tcp dport 443 dnat to 10.10.2.10` en el router. Copia `www.crt` a `web` como en el paso 8, y `curl -sS --cacert /root/www.crt --resolve www.oficina.lab:443:198.51.100.2 https://www.oficina.lab/`.
- **3.** En `/etc/tls` de `srv`: `openssl req -x509 -newkey rsa:2048 -nodes -days 365 -quiet -subj "/CN=CA de la oficina" -keyout ca.key -out ca.crt`; `openssl req -newkey rsa:2048 -nodes -quiet -subj /CN=www.oficina.lab -keyout www2.key -out www2.csr`; y `openssl x509 -req -in www2.csr -CA ca.crt -CAkey ca.key -days 30 -extfile san.ext -out www2.crt`, con `subjectAltName=DNS:www.oficina.lab,DNS:srv.oficina.lab` en `san.ext`.
- **4.** La web sí (el SNI va en claro); el archivo no (la ruta va dentro de lo cifrado).

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Fin del bloque 2. Borra todos los equipos y redes del taller:

```console
$ bash scripts/cleanup.sh -y
```

Si quieres volver a algún ejercicio, `bash scripts/escenario.sh NN` reconstruye la oficina tal y como estaba al empezarlo.

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `curl -sv URL` | Ver la conversación HTTP (y TLS) completa |
| `curl -si URL` / `curl -sI URL` | Cabeceras de la respuesta y cuerpo / solo cabeceras |
| `curl -d 'a=1&b=2' URL` | Enviar un formulario (`POST`) |
| `printf "GET / HTTP/1.1\r\nHost: …\r\n\r\n" \| nc HOST 80` | HTTP a mano |
| `tshark -r F.pcap -q -z follow,tcp,ascii,0` | Reconstruir una conexión TCP como texto |
| `openssl req -x509 -newkey rsa:2048 -nodes …` | Crear un certificado autofirmado |
| `openssl x509 -in F.crt -noout -subject -issuer -dates` | Leer un certificado |
| `openssl s_client -connect HOST:443 -brief` | Probar una conexión TLS y ver el certificado |
| `curl --cacert F.crt URL` | Verificar el servidor con un certificado o CA concretos |
| `socat openssl-listen:443,… tcp:127.0.0.1:80` | Poner TLS delante de un servicio que no lo tiene |
