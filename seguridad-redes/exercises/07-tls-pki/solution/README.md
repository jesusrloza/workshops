# Soluciones · 07

**1.**
```console
$ podman exec rl-pc1 sh -c 'openssl s_client -connect www.oficina.lab:443 -servername www.oficina.lab </dev/null 2>/dev/null | openssl x509 -noout -enddate -checkend 2592000; echo $?'
notAfter=Mar 10 01:37:40 2027 GMT
Certificate will not expire
0
```
2 592 000 segundos son 30 días. El código de salida es lo que importa para automatizarlo: 0 si aguanta ese plazo y 1 si caduca antes. Con 90 días (7 776 000 s), el mismo certificado ya avisa, porque le quedan unas horas menos de 90:

```console
$ podman exec rl-pc1 sh -c 'openssl s_client -connect www.oficina.lab:443 -servername www.oficina.lab </dev/null 2>/dev/null | openssl x509 -noout -checkend 7776000; echo $?'
Certificate will expire
1
```
Se mira el certificado **servido**, no el archivo: el fallo típico es renovar el archivo y olvidar reiniciar el servicio, que sigue con el viejo en memoria. Este comando, en un cron o en la monitorización y con alerta cuando sale 1, evita la caída. Mejor aún es no renovar a mano: con certificados de 90 días, la renovación automática (ACME, el protocolo de Let's Encrypt, que también existe para CA internas) es la manera normal.

**2.**
```console
$ podman exec rl-pc3 nmap -n -p 443 --script ssl-enum-ciphers 10.10.2.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-10 01:37 +0000
Nmap scan report for 10.10.2.10
Host is up (0.000053s latency).

PORT    STATE SERVICE
443/tcp open  https
| ssl-enum-ciphers: 
|   TLSv1.2: 
|     ciphers: 
|       TLS_ECDHE_ECDSA_WITH_AES_128_CBC_SHA (secp256r1) - A
|       TLS_ECDHE_ECDSA_WITH_AES_128_CBC_SHA256 (secp256r1) - A
|       TLS_ECDHE_ECDSA_WITH_AES_128_CCM (secp256r1) - A
|       TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256 (secp256r1) - A
|       TLS_ECDHE_ECDSA_WITH_AES_256_CBC_SHA (secp256r1) - A
|       TLS_ECDHE_ECDSA_WITH_AES_256_CBC_SHA384 (secp256r1) - A
|       TLS_ECDHE_ECDSA_WITH_AES_256_CCM (secp256r1) - A
|       TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384 (secp256r1) - A
|       TLS_ECDHE_ECDSA_WITH_ARIA_128_GCM_SHA256 (secp256r1) - A
|       TLS_ECDHE_ECDSA_WITH_ARIA_256_GCM_SHA384 (secp256r1) - A
|       TLS_ECDHE_ECDSA_WITH_CAMELLIA_128_CBC_SHA256 (secp256r1) - A
|       TLS_ECDHE_ECDSA_WITH_CAMELLIA_256_CBC_SHA384 (secp256r1) - A
|       TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305_SHA256 (secp256r1) - A
|     compressors: 
|       NULL
|     cipher preference: client
|   TLSv1.3: 
|     ciphers: 
|       TLS_AKE_WITH_AES_128_GCM_SHA256 (secp256r1) - A
|       TLS_AKE_WITH_AES_256_GCM_SHA384 (secp256r1) - A
|       TLS_AKE_WITH_CHACHA20_POLY1305_SHA256 (secp256r1) - A
|     cipher preference: client
|_  least strength: A

Nmap done: 1 IP address (1 host up) scanned in 0.20 seconds
```
Ya está bien: ni TLS 1.0 ni 1.1 (OpenSSL 3 no los ofrece por defecto), y todo con nota A. Lo que queda de TLS 1.2 son cifrados aceptables pero antiguos, como los CBC con SHA-1. Si todos los clientes son modernos, TLS 1.3 solo simplifica la lista:

```console
$ podman exec rl-srv pkill -f 'openssl-listen:443,'
$ podman exec -d rl-srv socat openssl-listen:443,reuseaddr,fork,cert=/etc/tls/www.crt,key=/etc/tls/www.key,verify=0,openssl-min-proto-version=TLS1.3 tcp:127.0.0.1:80
7d2e1a31ad8beed5c0215b2da901f901ff99899e2f630ed4bdf708fcf8084667
$ podman exec rl-pc3 nmap -n -p 443 --script ssl-enum-ciphers 10.10.2.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-10 01:37 +0000
Nmap scan report for 10.10.2.10
Host is up (0.000051s latency).

PORT    STATE SERVICE
443/tcp open  https
| ssl-enum-ciphers: 
|   TLSv1.3: 
|     ciphers: 
|       TLS_AKE_WITH_AES_128_GCM_SHA256 (secp256r1) - A
|       TLS_AKE_WITH_AES_256_GCM_SHA384 (secp256r1) - A
|       TLS_AKE_WITH_CHACHA20_POLY1305_SHA256 (secp256r1) - A
|     cipher preference: client
|_  least strength: A

Nmap done: 1 IP address (1 host up) scanned in 0.18 seconds
$ podman exec rl-pc1 curl -sS --tls-max 1.2 https://www.oficina.lab/
curl: (35) TLS connect error: error:0A00042E:SSL routines::tlsv1 alert protocol version
$ podman exec rl-pc1 curl -sS https://www.oficina.lab/
Hola desde srv
```
`pkill -f 'openssl-listen:443,'` para solo el `socat` del 443 y deja el del panel. Un cliente que solo hable TLS 1.2 se queda fuera (`protocol version`): antes de hacerlo en una web pública, hay que mirar qué clientes la usan. Para un panel interno o una API entre servicios propios es lo razonable.

**3.**
```console
$ podman exec rl-pc2 cat /root/ca/ca.crt | podman exec -i rl-web sh -c 'cat > /root/ca-oficina.crt'
$ podman exec rl-web curl -sS --cacert /root/ca-oficina.crt https://198.51.100.2/
curl: (60) SSL: no alternative certificate subject name matches target ipv4 address '198.51.100.2'
More details here: https://curl.se/docs/sslcerts.html

curl failed to verify the legitimacy of the server and therefore could not
establish a secure connection to it. To learn more about this situation and
how to fix it, please visit the webpage mentioned above.
$ podman exec rl-web curl -sS --cacert /root/ca-oficina.crt --resolve www.oficina.lab:443:198.51.100.2 https://www.oficina.lab/
Hola desde srv
```
La firma es buena y el problema es el nombre: se pidió una IP y el certificado solo vale para `www.oficina.lab` y `srv.oficina.lab`. Con `--resolve`, `curl` pide el nombre correcto a la IP pública, como haría un cliente real después de preguntar al DNS público. El DNAT del 04 no cambia nada de TLS: el router traduce direcciones y `srv` sigue presentando el mismo certificado.

Se podría añadir `IP:198.51.100.2` al `subjectAltName`, pero los certificados para IPs son raros: las IPs cambian, y los nombres son lo que la gente escribe. Y una CA propia solo sirve para los equipos que controlas. Una web abierta a cualquiera en internet necesita un certificado de una CA pública.

**4.**
```console
$ podman exec -it rl-pc2 sh
pc2:/# openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout /root/ca/intermedia.key -out /root/ca/intermedia.csr -subj "/O=Oficina Lab/CN=CA intermedia de servidores"
-----
pc2:/# printf '%s\n' 'basicConstraints = critical, CA:TRUE, pathlen:0' 'keyUsage = critical, keyCertSign, cRLSign' > /root/ca/intermedia.ext
pc2:/# openssl x509 -req -in /root/ca/intermedia.csr -CA /root/ca/ca.crt -CAkey /root/ca/ca.key -days 1825 -extfile /root/ca/intermedia.ext -out /root/ca/intermedia.crt
Certificate request self-signature ok
subject=O=Oficina Lab, CN=CA intermedia de servidores
pc2:/# openssl x509 -req -in /root/ca/www.csr -CA /root/ca/intermedia.crt -CAkey /root/ca/intermedia.key -days 90 -extfile /root/ca/servidor.ext -out /root/ca/www-int.crt
Certificate request self-signature ok
subject=O=Oficina Lab, CN=www.oficina.lab
pc2:/# openssl verify -CAfile /root/ca/ca.crt /root/ca/www-int.crt
O=Oficina Lab, CN=www.oficina.lab
error 20 at 0 depth lookup: unable to get local issuer certificate
error /root/ca/www-int.crt: verification failed
pc2:/# openssl verify -CAfile /root/ca/ca.crt -untrusted /root/ca/intermedia.crt /root/ca/www-int.crt
/root/ca/www-int.crt: OK
pc2:/# cat /root/ca/www-int.crt /root/ca/intermedia.crt > /root/ca/cadena.crt
pc2:/# exit
```
Sin la intermedia, el certificado no llega a la raíz (`error 20`). Con ella (`-untrusted`: «úsala para construir la cadena, pero no confíes en ella por sí sola»), sí. Por eso el servidor tiene que enviar **la cadena**: su certificado y, detrás, el de la intermedia. La raíz no se envía: el cliente ya la tiene, y si la recibiera del servidor no le serviría de nada.

```console
$ podman exec rl-pc2 cat /root/ca/cadena.crt | podman exec -i rl-srv sh -c 'cat > /etc/tls/cadena.crt'
$ podman exec rl-srv pkill -f 'openssl-listen:443,'
$ podman exec -d rl-srv socat openssl-listen:443,reuseaddr,fork,cert=/etc/tls/cadena.crt,key=/etc/tls/www.key,verify=0 tcp:127.0.0.1:80
788a0862245adb1b8639f66c90f0c2deedc5714d868c69db31bdf4c6ea2277a2
$ podman exec rl-pc1 curl -sS https://www.oficina.lab/
Hola desde srv
$ podman exec rl-pc1 sh -c 'openssl s_client -connect www.oficina.lab:443 -servername www.oficina.lab </dev/null 2>/dev/null | grep -E "^ [0-9] s:|^   i:|^Verify return"'
 0 s:O=Oficina Lab, CN=www.oficina.lab
   i:O=Oficina Lab, CN=CA intermedia de servidores
 1 s:O=Oficina Lab, CN=CA intermedia de servidores
   i:O=Oficina Lab, CN=CA de la oficina
Verify return code: 0 (ok)
```
`pc1` no ha cambiado nada: confía en la raíz, y la cadena llega hasta ella. Esto es lo que se gana:

- **La raíz se guarda apagada.** Solo se usa para firmar o renovar intermedias, unas pocas veces en años. Su clave puede vivir en un equipo sin red o en una caja fuerte.
- **Si se pierde una intermedia**, se revoca y se crea otra con la raíz, y los clientes no se tocan. Si se pierde la raíz, hay que volver a repartir una CA nueva a todos los equipos.
- **`pathlen:0`:** la intermedia firma certificados finales, pero no otras CA. Si se la roban, el ladrón no puede crear su propia jerarquía.

Todas las CA públicas funcionan así: los navegadores traen las raíces, y las webs se firman con intermedias.

Para dejarlo todo como al final del ejercicio: `bash scripts/escenario.sh 07`.
