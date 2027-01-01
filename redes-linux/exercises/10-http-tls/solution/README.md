# Soluciones · 10

**1.**
```console
$ podman exec rl-pc1 sh -c 'printf "GET /noexiste HTTP/1.1\r\nHost: www.oficina.lab\r\nConnection: close\r\n\r\n" | nc www.oficina.lab 80'
HTTP/1.1 404 Not Found
Date: Tue, 08 Dec 2026 00:59:32 GMT
Connection: close
Content-type: text/html

<HTML><HEAD><TITLE>404 Not Found</TITLE></HEAD>
<BODY><H1>404 Not Found</H1>
The requested URL was not found
</BODY></HTML>
$ podman exec rl-pc1 sh -c 'printf "HEAD / HTTP/1.1\r\nHost: www.oficina.lab\r\nConnection: close\r\n\r\n" | nc www.oficina.lab 80'
HTTP/1.1 200 OK
Date: Tue, 08 Dec 2026 00:59:32 GMT
Connection: close
Content-type: text/html
Accept-Ranges: bytes
Last-Modified: Tue, 08 Dec 2026 00:57:07 GMT
ETag: "6b1755e3-f"
Content-Length: 15

Hola desde srv
```
La página que no existe da `404` y una página de error en el cuerpo: el código es lo que entienden los programas, el cuerpo es para las personas. `HEAD` pide "lo mismo que `GET`, pero solo las cabeceras": sirve para saber si algo existe, cuánto mide o cuándo cambió sin descargarlo. El estándar dice que la respuesta no lleva cuerpo… y el `httpd` de busybox lo envía igualmente. Un servidor no siempre cumple el protocolo al pie de la letra, y solo lo descubres mirando la conversación en bruto. `curl -I`, que también usa `HEAD`, no lo notaría: no lee el cuerpo de una respuesta a `HEAD`.

**2.**
```console
$ podman exec rl-router nft add rule ip nat prerouting iifname wan tcp dport 443 dnat to 10.10.2.10
$ podman exec rl-srv cat /etc/tls/www.crt | podman exec -i rl-web sh -c "cat > /root/www.crt"
$ podman exec rl-web curl -sS --cacert /root/www.crt --resolve www.oficina.lab:443:198.51.100.2 https://www.oficina.lab/
Hola desde srv
```
`--resolve NOMBRE:PUERTO:IP` le dice a `curl` "conecta a esta IP, pero haz como si hubieras resuelto este nombre": envía `www.oficina.lab` en el SNI y lo compara con el certificado. Es lo que pasaría si el DNS público de `oficina.lab` apuntara a la IP de la `wan` del router. El router no toca TLS: reenvía los paquetes cifrados a `srv`, que es quien tiene la clave.

**3.**
```console
$ podman exec rl-srv sh -c 'cd /etc/tls && openssl req -x509 -newkey rsa:2048 -nodes -days 365 -quiet -subj "/CN=CA de la oficina" -keyout ca.key -out ca.crt'
-----
$ podman exec rl-srv sh -c 'cd /etc/tls && openssl req -newkey rsa:2048 -nodes -quiet -subj /CN=www.oficina.lab -keyout www2.key -out www2.csr'
-----
$ podman exec rl-srv sh -c 'echo subjectAltName=DNS:www.oficina.lab,DNS:srv.oficina.lab > /etc/tls/san.ext'
$ podman exec rl-srv sh -c 'cd /etc/tls && openssl x509 -req -in www2.csr -CA ca.crt -CAkey ca.key -days 30 -extfile san.ext -out www2.crt'
Certificate request self-signature ok
subject=CN=www.oficina.lab
$ podman exec rl-srv openssl x509 -in /etc/tls/www2.crt -noout -subject -issuer
subject=CN=www.oficina.lab
issuer=CN=CA de la oficina
$ podman exec rl-srv pkill socat
$ podman exec -d rl-srv socat openssl-listen:443,reuseaddr,fork,cert=/etc/tls/www2.crt,key=/etc/tls/www2.key,verify=0 tcp:127.0.0.1:80
$ podman exec rl-srv cat /etc/tls/ca.crt | podman exec -i rl-pc1 sh -c "cat > /root/ca.crt"
$ podman exec rl-pc1 curl -sS --cacert /root/ca.crt https://www.oficina.lab/
Hola desde srv
$ podman exec rl-pc1 curl -sS --cacert /root/www.crt https://www.oficina.lab/
curl: (60) SSL certificate problem: unable to get local issuer certificate
More details here: https://curl.se/docs/sslcerts.html

curl failed to verify the legitimacy of the server and therefore could not
establish a secure connection to it. To learn more about this situation and
how to fix it, please visit the webpage mentioned above.
$ podman exec rl-srv pkill socat
$ podman exec -d rl-srv socat openssl-listen:443,reuseaddr,fork,cert=/etc/tls/www.crt,key=/etc/tls/www.key,verify=0 tcp:127.0.0.1:80
```
Ahora el `issuer` es la CA, no el propio certificado. `pc1` solo guarda `ca.crt`, y con él se fía de **cualquier** certificado que firme esa CA: el de hoy, el que lo sustituya cuando caduque o el de un servidor nuevo. Con el certificado viejo (`www.crt`) la verificación falla: `pc1` no conoce al firmante del nuevo.

Así funciona internet: tu sistema trae unas pocas decenas de CA de confianza, y cada web presenta un certificado firmado por una de ellas (normalmente con un certificado intermedio entre ambos: una **cadena**). Por eso la clave de una CA es lo más protegido de todo: quien la robe puede fabricar certificados válidos para cualquier nombre. Y por eso, si en una empresa te piden instalar "su" CA en tu equipo, esa empresa puede inspeccionar tu tráfico HTTPS.

**4.**
```console
$ podman exec -d rl-router tcpdump -U -ni lan -c 20 -w /tmp/sni.pcap tcp port 443
$ podman exec rl-pc1 curl -sk -o /dev/null https://www.oficina.lab/secreto/nomina.pdf
$ podman exec rl-router tshark -r /tmp/sni.pcap -Y tls.handshake.type==1 -T fields -e ip.src -e ip.dst -e tls.handshake.extensions_server_name
10.10.1.10	10.10.2.10	www.oficina.lab
10.10.1.10	10.10.2.10	www.oficina.lab
```
La web, sí: el SNI va en claro en el Client Hello (aparece dos veces por el Hello Retry Request del paso 7). El archivo, no: la ruta `/secreto/nomina.pdf` viaja dentro de la petición HTTP, que ya va cifrada. Como mucho, el tamaño de la respuesta da alguna pista. Hay una extensión para cifrar también el SNI, ECH (*Encrypted Client Hello*), que van adoptando los navegadores y los grandes proveedores.
