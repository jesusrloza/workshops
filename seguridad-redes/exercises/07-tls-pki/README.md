# 07 · TLS y PKI

> **Objetivo:** que la oficina deje de aceptar certificados a ciegas. Crearás una autoridad de certificación (CA) propia, firmarás con ella el certificado de la web de `srv`, harás que los equipos confíen en esa CA en lugar de en cada certificado suelto, y protegerás el panel de administración con **TLS mutuo** (mTLS), en el que también el cliente presenta un certificado.

![La cadena de confianza: la CA de la oficina (en pc2) firma el certificado de srv y el de ana. pc1 confía en la CA, así que acepta el certificado de srv; srv también confía en ella, así que en el puerto 8443 acepta el certificado de ana y rechaza cualquier otro](../../docs/assets/diagrams/tls-pki.svg)

Sigues con la oficina del 06. Desde Redes Linux 10, `srv` sirve HTTPS con un certificado **autofirmado**, y en `pc1` lo aceptabas con `--cacert` apuntando a ese mismo certificado. Funciona con un servidor. Con veinte, cada equipo tendría que conocer veinte certificados, y renovarlos uno a uno. Lo que acaba pasando en la práctica es peor: la gente aprende a pulsar «continuar de todos modos», y entonces TLS ya no protege de nada. El SSH del 06 tenía el mismo problema con `known_hosts`. La solución, en los dos casos, es confiar en **quien firma** y no en cada clave.

## Antes de empezar

```console
$ bash exercises/07-tls-pki/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 06` reconstruye la oficina con el SSH del 06.

## Pasos

### Paso 1 — El certificado autofirmado

```console
$ podman exec rl-pc1 curl -sS https://www.oficina.lab/
curl: (60) SSL certificate problem: self-signed certificate
More details here: https://curl.se/docs/sslcerts.html

curl failed to verify the legitimacy of the server and therefore could not
establish a secure connection to it. To learn more about this situation and
how to fix it, please visit the webpage mentioned above.
$ podman exec rl-pc1 sh -c 'openssl s_client -connect www.oficina.lab:443 -servername www.oficina.lab </dev/null 2>/dev/null | grep -E "^ [0-9] s:|^   i:|^Verify return"'
 0 s:CN=www.oficina.lab
   i:CN=www.oficina.lab
Verify return code: 18 (self-signed certificate)
$ podman exec rl-pc1 curl -sS --cacert /root/www.crt https://www.oficina.lab/
Hola desde srv
```

```anatomia
podman exec rl-pc1 sh -c 'openssl s_client -connect www.oficina.lab:443 -servername www.oficina.lab </dev/null 2>/dev/null | grep -E "^ [0-9] s:|^   i:|^Verify return"'
podman exec rl-pc1 sh -c → shell en `pc1` para poder usar tuberías
openssl s_client → cliente TLS de diagnóstico: hace el saludo y enseña el certificado
-connect www.oficina.lab:443 → a qué servidor y puerto conectarse
-servername www.oficina.lab → el nombre que se envía en el SNI, para que el servidor elija su certificado
</dev/null → entrada vacía: así `s_client` cierra al terminar el saludo
2>/dev/null → descarta los mensajes de error
grep -E "^ [0-9] s:|^   i:|^Verify return" → se queda con las líneas de la cadena (sujeto `s:` y emisor `i:`) y con el resultado de la verificación
```

`openssl s_client` es el `curl` de TLS: hace la conexión y enseña lo que el servidor presenta. `s:` es el sujeto del certificado (para quién es) e `i:` el emisor (quién lo firmó). Aquí son el mismo: `srv` se firmó a sí mismo. Un certificado autofirmado dice «soy `www.oficina.lab` porque lo digo yo». El cifrado funciona igual, pero nadie respalda la identidad: un atacante en medio puede fabricar otro igual en un segundo.

Una **PKI** (infraestructura de clave pública) resuelve eso con una tercera parte. Una **CA** firma los certificados de los servidores después de comprobar que son quien dicen. Los clientes confían en la CA, una sola vez, y con eso aceptan todo lo que ella firme. En internet, las CA son empresas (o Let's Encrypt) que vienen de serie en los sistemas. Para una red interna, lo normal es una CA propia.

### Paso 2 — La CA de la oficina

La CA es un par de claves y un certificado autofirmado, el único que lo está a propósito. Su clave privada es lo más delicado de todo el sistema: quien la tenga puede fabricar un certificado válido para **cualquier** nombre. Por eso va en un equipo aparte. En el laboratorio, `pc2` hace ese papel:

```console
$ podman exec -it rl-pc2 sh
pc2:/# mkdir -p /root/ca && cd /root/ca && openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout ca.key -out ca.crt -days 3650 -subj "/O=Oficina Lab/CN=CA de la oficina" -addext "keyUsage = critical, keyCertSign, cRLSign"
-----
pc2:/# chmod 600 /root/ca/ca.key
pc2:/# openssl x509 -in /root/ca/ca.crt -noout -subject -issuer -dates -ext basicConstraints,keyUsage
subject=O=Oficina Lab, CN=CA de la oficina
issuer=O=Oficina Lab, CN=CA de la oficina
notBefore=Dec 10 01:35:19 2026 GMT
notAfter=Dec  7 01:35:19 2036 GMT
X509v3 Basic Constraints: critical
    CA:TRUE
X509v3 Key Usage: critical
    Certificate Sign, CRL Sign
pc2:/# ls -l /root/ca
total 8
-rw-r--r--    1 root     root           676 Dec 10 01:35 ca.crt
-rw-------    1 root     root           241 Dec 10 01:35 ca.key
pc2:/# exit
```

- **`-x509`:** un certificado directamente, autofirmado, en lugar de una petición.
- **`-newkey ec … P-256`:** una clave de curva elíptica. Es igual de segura que una RSA de 3072 bits, y mucho más pequeña y rápida.
- **`-noenc`:** la clave sin cifrar, para el laboratorio. Una CA de verdad la cifra con una frase, o la guarda en un HSM.
- **`CA:TRUE`** y **`keyCertSign`:** este certificado puede firmar otros. Un certificado normal lleva `CA:FALSE`: si alguien roba el de la web, no puede usarlo para firmar.
- **10 años:** la CA vive mucho; los certificados que firma, poco.

`ca.crt` es público: se repartirá a todos los equipos. `ca.key` no sale nunca de `pc2`.

### Paso 3 — Un certificado para srv

El orden importa: **la clave privada de `srv` se genera en `srv` y no se mueve de ahí**. `srv` crea una **petición de firma** (CSR): su clave pública y el nombre que quiere, firmados con su clave privada para demostrar que la tiene. Lo que viaja a la CA es la petición, nunca la clave.

```console
$ podman exec rl-srv openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout /etc/tls/www.key -out /etc/tls/www.csr -subj "/O=Oficina Lab/CN=www.oficina.lab"
-----
$ podman exec rl-srv cat /etc/tls/www.csr
-----BEGIN CERTIFICATE REQUEST-----
MIHsMIGSAgEAMDAxFDASBgNVBAoMC09maWNpbmEgTGFiMRgwFgYDVQQDDA93d3cu
b2ZpY2luYS5sYWIwWTATBgcqhkjOPQIBBggqhkjOPQMBBwNCAAQdqG459VVDgrpQ
avw9JGUQFXHMp1GRm1h7TxBWZuGzNvEcuGN3buCI0nXKY6cn4BEcG+Poj8WcxMk4
paecsU9boAAwCgYIKoZIzj0EAwIDSQAwRgIhAIc82TEl/QEjXOiIahxKOxHn1EPs
P8TE+M94BhaAQdnoAiEA0RBey1+6GylIpVQnqWzP2vABn2+sYh91aNbA6P44Nt4=
-----END CERTIFICATE REQUEST-----
$ podman exec rl-srv cat /etc/tls/www.csr | podman exec -i rl-pc2 sh -c 'cat > /root/ca/www.csr'
```

```anatomia
podman exec rl-srv openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout /etc/tls/www.key -out /etc/tls/www.csr -subj "/O=Oficina Lab/CN=www.oficina.lab"
podman exec rl-srv → corre en `rl-srv`, el dueño del certificado
openssl req -new → crea una petición de firma (CSR) para pedírsela a la CA
-newkey ec -pkeyopt ec_paramgen_curve:P-256 → genera a la vez una clave nueva de curva elíptica P-256
-noenc → la clave privada se guarda sin cifrar (para que el servicio arranque solo)
-keyout /etc/tls/www.key → dónde queda la clave privada
-out /etc/tls/www.csr → dónde queda la petición, que es lo único que se envía a la CA
-subj "/O=Oficina Lab/CN=www.oficina.lab" → la identidad pedida: organización y nombre común, sin preguntas interactivas
```

La CA revisa la petición antes de firmar: que la firma es buena y que el nombre es el que debe. Después decide qué lleva el certificado en un archivo de **extensiones**:

```console
$ podman exec -it rl-pc2 sh
pc2:/# openssl req -in /root/ca/www.csr -noout -subject -verify
Certificate request self-signature verify OK
subject=O=Oficina Lab, CN=www.oficina.lab
pc2:/# printf '%s\n' 'subjectAltName = DNS:www.oficina.lab, DNS:srv.oficina.lab' 'extendedKeyUsage = serverAuth' 'keyUsage = critical, digitalSignature' 'basicConstraints = critical, CA:FALSE' > /root/ca/servidor.ext
pc2:/# openssl x509 -req -in /root/ca/www.csr -CA /root/ca/ca.crt -CAkey /root/ca/ca.key -days 90 -extfile /root/ca/servidor.ext -out /root/ca/www.crt
Certificate request self-signature ok
subject=O=Oficina Lab, CN=www.oficina.lab
pc2:/# openssl x509 -in /root/ca/www.crt -noout -subject -issuer -dates -ext subjectAltName,extendedKeyUsage
subject=O=Oficina Lab, CN=www.oficina.lab
issuer=O=Oficina Lab, CN=CA de la oficina
notBefore=Dec 10 01:35:29 2026 GMT
notAfter=Mar 10 01:35:29 2027 GMT
X509v3 Subject Alternative Name: 
    DNS:www.oficina.lab, DNS:srv.oficina.lab
X509v3 Extended Key Usage: 
    TLS Web Server Authentication
pc2:/# exit
```

| Extensión | Qué dice |
|---|---|
| `subjectAltName` | Los nombres para los que vale. Los navegadores y `curl` **solo** miran esta lista, no el `CN` |
| `extendedKeyUsage = serverAuth` | Sirve para identificar a un servidor TLS, y para nada más |
| `basicConstraints = CA:FALSE` | No puede firmar otros certificados |
| `-days 90` | Caduca en tres meses. Un certificado corto limita el daño si se roba la clave; es lo que hace Let's Encrypt, y lo que exigirán los navegadores |

Ahora el certificado vuelve a `srv`, y el servidor HTTPS (el `socat` de Redes Linux 10) se reinicia con él:

```console
$ podman exec rl-pc2 cat /root/ca/www.crt | podman exec -i rl-srv sh -c 'cat > /etc/tls/www.crt'
$ podman exec rl-srv pkill socat
$ podman exec -d rl-srv socat openssl-listen:443,reuseaddr,fork,cert=/etc/tls/www.crt,key=/etc/tls/www.key,verify=0 tcp:127.0.0.1:80
bb346a350ad0a9bd0c1fbc9bd9f68d1a9a9657d4bebcd08540c43e4824d0e355
$ podman exec rl-pc1 curl -sS https://www.oficina.lab/
curl: (60) SSL certificate problem: unable to get local issuer certificate
More details here: https://curl.se/docs/sslcerts.html

curl failed to verify the legitimacy of the server and therefore could not
establish a secure connection to it. To learn more about this situation and
how to fix it, please visit the webpage mentioned above.
```

```anatomia
podman exec -d rl-srv socat openssl-listen:443,reuseaddr,fork,cert=/etc/tls/www.crt,key=/etc/tls/www.key,verify=0 tcp:127.0.0.1:80
podman exec -d rl-srv socat → `socat` en segundo plano en `srv`: une dos extremos y pasa los datos de uno a otro
openssl-listen:443 → extremo 1: escucha en el 443 y habla TLS
reuseaddr → permite reabrir el puerto enseguida si se reinicia
fork → un proceso hijo por cada conexión, para atender a varios clientes
cert=/etc/tls/www.crt,key=/etc/tls/www.key → certificado que presenta y su clave privada
verify=0 → no pide certificado al cliente (aún no hay TLS mutuo)
tcp:127.0.0.1:80 → extremo 2: lo descifrado se reenvía en claro al nginx local
```

El error ha cambiado: ya no es «autofirmado» sino «no encuentro al emisor». `pc1` aún no sabe nada de la CA.

### Paso 4 — Confiar en la CA

Primero, solo para una petición, con `--cacert`. Esta vez es el certificado de la **CA**, no el del servidor:

```console
$ podman exec rl-pc2 cat /root/ca/ca.crt | podman exec -i rl-pc1 sh -c 'cat > /root/ca.crt'
$ podman exec rl-pc1 curl -sS --cacert /root/ca.crt https://www.oficina.lab/
Hola desde srv
```

Para que valga para todos los programas del equipo, va al **almacén de confianza** del sistema: el archivo con las CA de internet que usan `curl`, `openssl` y casi todo lo demás. En Alpine con el paquete `ca-certificates` se pondría en `/usr/local/share/ca-certificates/` y se ejecutaría `update-ca-certificates`. La imagen del laboratorio trae solo el archivo final, así que se añade al final:

```console
$ podman exec rl-pc1 sh -c 'cat /root/ca.crt >> /etc/ssl/certs/ca-certificates.crt'
$ podman exec rl-pc1 curl -sS https://www.oficina.lab/
Hola desde srv
$ podman exec rl-pc1 sh -c 'openssl s_client -connect www.oficina.lab:443 -servername www.oficina.lab </dev/null 2>/dev/null | grep -E "^ [0-9] s:|^   i:|^Verify return|^New,"'
 0 s:O=Oficina Lab, CN=www.oficina.lab
   i:O=Oficina Lab, CN=CA de la oficina
New, TLSv1.3, Cipher is TLS_AES_256_GCM_SHA384
Verify return code: 0 (ok)
```

`Verify return code: 0 (ok)`: la cadena llega hasta una CA de confianza, y el nombre encaja. Las dos cosas cuentan. Si pides la misma web por su IP:

```console
$ podman exec rl-pc1 curl -sS https://10.10.2.10/
curl: (60) SSL: no alternative certificate subject name matches target ipv4 address '10.10.2.10'
More details here: https://curl.se/docs/sslcerts.html

curl failed to verify the legitimacy of the server and therefore could not
establish a secure connection to it. To learn more about this situation and
how to fix it, please visit the webpage mentioned above.
$ podman exec rl-pc3 curl -sS https://www.oficina.lab/
curl: (60) SSL certificate problem: unable to get local issuer certificate
More details here: https://curl.se/docs/sslcerts.html

curl failed to verify the legitimacy of the server and therefore could not
establish a secure connection to it. To learn more about this situation and
how to fix it, please visit the webpage mentioned above.
```

Una firma válida para **otro** nombre no sirve: si sirviera, cualquier certificado legítimo valdría para suplantar a cualquier servidor. Y `pc3`, que no tiene la CA, sigue sin fiarse: la confianza es de cada equipo. Repartir la CA a todos es parte del trabajo de montar una PKI. En una empresa se hace con directivas de grupo, con la herramienta de gestión de equipos o con Ansible.

> **Ojo con añadir CA.** Una CA en el almacén puede firmar certificados para **cualquier** nombre, también `www.tu-banco.com`, y el equipo los aceptará. Añade solo CA que controles, y nunca las que te pida instalar una web o un programa cualquiera.

### Paso 5 — TLS mutuo para el panel

En el 06 llegabas al panel de `srv` con un túnel SSH. Otra forma de protegerlo es que el **cliente** también presente un certificado firmado por la CA. Es **mTLS**: el servidor demuestra quién es, y el cliente también. Sin certificado no hay ni conexión, así que el panel no queda expuesto a contraseñas débiles ni a fallos en su pantalla de acceso.

Otro `socat` en `srv`, en el 8443, delante del panel. `verify=1` exige certificado de cliente, y `cafile` dice qué CA debe haberlo firmado. Los dos firewalls, de nuevo: la regla de `srv` delante de su `log` (mira tu *handle*; 10 si hiciste el 06 a mano, 11 con `escenario.sh 06`):

```console
$ podman exec rl-pc2 cat /root/ca/ca.crt | podman exec -i rl-srv sh -c 'cat > /etc/tls/ca.crt'
$ podman exec -d rl-srv socat openssl-listen:8443,reuseaddr,fork,cert=/etc/tls/www.crt,key=/etc/tls/www.key,cafile=/etc/tls/ca.crt,verify=1 tcp:127.0.0.1:8080
c69f663a6d7c30802d1e3d50e9b87b42112a6468109c508423fd9c971fd8e377
$ podman exec rl-srv nft -a list chain inet filtro entrada | grep log
		log prefix "srv-descarta " group 1 # handle 11
$ podman exec rl-srv nft insert rule inet filtro entrada position 11 ip saddr 10.10.1.0/24 tcp dport 8443 accept
$ podman exec rl-router nft add rule inet filtro lan_dmz tcp dport 8443 accept
$ podman exec rl-pc1 curl -sS https://srv.oficina.lab:8443/
curl: (56) OpenSSL SSL_read: OpenSSL/3.5.10: error:0A00045C:SSL routines::tlsv13 alert certificate required, errno 0
```

`certificate required`: el servidor pidió un certificado y `curl` no tenía ninguno. Crea el de `ana` igual que el de `srv`: la clave y la petición en su equipo, y la firma en la CA. Cambian las extensiones: `clientAuth`, y sin `subjectAltName`, porque no identifica a un servidor sino a una persona.

```console
$ podman exec rl-pc1 openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout /root/ana.key -out /root/ana.csr -subj "/O=Oficina Lab/CN=ana"
-----
$ podman exec rl-pc1 cat /root/ana.csr | podman exec -i rl-pc2 sh -c 'cat > /root/ca/ana.csr'
$ podman exec -it rl-pc2 sh
pc2:/# printf '%s\n' 'extendedKeyUsage = clientAuth' 'keyUsage = critical, digitalSignature' 'basicConstraints = critical, CA:FALSE' > /root/ca/cliente.ext
pc2:/# openssl x509 -req -in /root/ca/ana.csr -CA /root/ca/ca.crt -CAkey /root/ca/ca.key -days 30 -extfile /root/ca/cliente.ext -out /root/ca/ana.crt
Certificate request self-signature ok
subject=O=Oficina Lab, CN=ana
pc2:/# exit
$ podman exec rl-pc2 cat /root/ca/ana.crt | podman exec -i rl-pc1 sh -c 'cat > /root/ana.crt'
$ podman exec rl-pc1 curl -sS --cert /root/ana.crt --key /root/ana.key https://srv.oficina.lab:8443/
Panel de administración de srv
```

Dentro. ¿Y un certificado que diga ser de `ana`, pero que no haya firmado la CA?

```console
$ podman exec rl-pc1 openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout /tmp/falso.key -out /tmp/falso.crt -days 1 -subj "/O=Oficina Lab/CN=ana"
-----
$ podman exec rl-pc1 curl -sS --cert /tmp/falso.crt --key /tmp/falso.key https://srv.oficina.lab:8443/
curl: (56) OpenSSL SSL_read: OpenSSL/3.5.10: error:0A000418:SSL routines::tlsv1 alert unknown ca, errno 0
```

`unknown ca`: el nombre es el mismo, pero la firma no es de la CA de la oficina. Es exactamente lo que el paso 1 no podía comprobar.

> **Del laboratorio a FortiGate.** Los certificados aparecen por todas partes en un FortiGate:
>
> | FortiGate | Aquí |
> |---|---|
> | *System → Certificates*: importar una **CA** para que el equipo confíe en ella | Añadir `ca.crt` al almacén (paso 4) |
> | Certificado local para el HTTPS de administración (`set admin-server-cert`) | El certificado de `srv` (paso 3) |
> | Generar una CSR en el FortiGate y firmarla fuera | La petición de `srv`, firmada en `pc2` (paso 3) |
> | Usuarios PKI (`config user peer`) para la VPN SSL o el acceso de administración | El certificado de cliente de `ana` (paso 5) |
> | **Inspección SSL profunda** (*deep inspection*) | El FortiGate actúa de CA: descifra, inspecciona y vuelve a firmar cada web con su propia CA. Por eso hay que instalar esa CA en todos los equipos, y por eso es un poder enorme: el aviso del paso 4 |

### Paso 6 — Guardar los certificados

Solo las partes públicas. Las claves privadas no salen de sus equipos, y menos a un repositorio:

```console
$ podman cp rl-pc2:/root/ca/ca.crt exercises/07-tls-pki/
$ podman cp rl-srv:/etc/tls/www.crt exercises/07-tls-pki/
```

Los archivos de extensiones están en [`solution/`](solution/): [`servidor.ext`](solution/servidor.ext) y [`cliente.ext`](solution/cliente.ext).

## Verifica

```console
$ bash exercises/07-tls-pki/check.sh
```

Comprueba la CA y los permisos de su clave, que `srv` sirve un certificado firmado por ella para su nombre y de corta duración, que `pc1` confía sin opciones, que el panel exige certificado y acepta el de `ana`, y que lo que guardaste se verifica con la CA.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Un certificado que caduca sin que nadie se entere tumba un servicio. Escribe un comando que, desde `pc1`, avise si el certificado que **sirve** `srv` caduca en menos de 30 días.
2. ⭐⭐ Mira el HTTPS de `srv` con los ojos del 01: ¿qué versiones de TLS y qué cifrados ofrece? Haz que solo acepte TLS 1.3 y compruébalo.
3. ⭐⭐ Desde internet, la web se publica en `198.51.100.2` (04). Dale a `web` la CA y pide `https://198.51.100.2/`. ¿Por qué falla, y cómo se arregla sin tocar el certificado?
4. ⭐⭐⭐ En una PKI de verdad, la CA raíz no firma servidores: firma una **CA intermedia**, y la raíz se guarda apagada. Crea una intermedia de servidores, firma con ella un certificado nuevo para `srv` y haz que `pc1` lo acepte sin añadir nada a su almacén.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `openssl x509 -checkend SEGUNDOS` dice si un certificado caduca antes de ese plazo, y su código de salida sirve para un script. El certificado servido se saca con `openssl s_client`.
- **2.** `nmap --script ssl-enum-ciphers`. En `socat`, las opciones de OpenSSL empiezan por `openssl-`: busca la versión mínima del protocolo.
- **3.** Lee el error: ¿qué nombre se pide y qué nombres lleva el certificado? `curl --resolve` dice a qué IP ir para un nombre.
- **4.** La intermedia es una CA más (`CA:TRUE`, con `pathlen:0`) firmada por la raíz. El servidor tiene que enviar su certificado **y** el de la intermedia.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `openssl s_client -connect www.oficina.lab:443 -servername www.oficina.lab </dev/null 2>/dev/null | openssl x509 -noout -enddate -checkend 2592000`.
- **2.** `nmap -n -p 443 --script ssl-enum-ciphers 10.10.2.10` desde `pc3`; después, `socat openssl-listen:443,…,openssl-min-proto-version=TLS1.3 …`, y `curl --tls-max 1.2` para comprobar que se rechaza.
- **3.** `curl --cacert ca.crt --resolve www.oficina.lab:443:198.51.100.2 https://www.oficina.lab/`. En la vida real, lo hace el DNS público.
- **4.** En `pc2`: petición para la intermedia, firma con `basicConstraints = critical, CA:TRUE, pathlen:0` y `keyUsage = critical, keyCertSign, cRLSign`; firma `www.csr` con `-CA intermedia.crt -CAkey intermedia.key`; `cat www.crt intermedia.crt > cadena.crt`; y `socat … cert=/etc/tls/cadena.crt`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Nada que limpiar: el ejercicio 08 parte de esta oficina. Si la apagas o reinicias, `bash scripts/escenario.sh 07` la reconstruye (sin los retos).

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `openssl s_client -connect HOST:PUERTO -servername HOST` | Ver qué certificado presenta un servidor, y si se verifica |
| `openssl x509 -in C -noout -subject -issuer -dates -ext …` | Leer un certificado |
| `openssl req -x509 -newkey ec … -keyout ca.key -out ca.crt` | Crear una CA (certificado autofirmado) |
| `openssl req -new -newkey ec … -keyout K -out CSR -subj …` | Crear una clave y su petición de firma |
| `openssl x509 -req -in CSR -CA ca.crt -CAkey ca.key -days N -extfile E` | Firmar una petición con la CA |
| `openssl verify -CAfile ca.crt C` | Comprobar que un certificado lo firmó la CA |
| `curl --cacert ca.crt` / `--cert C --key K` | Confiar en una CA / presentar un certificado de cliente |
| `socat openssl-listen:P,cert=…,key=…,cafile=…,verify=1 tcp:…` | Servidor TLS que exige certificado de cliente (mTLS) |
