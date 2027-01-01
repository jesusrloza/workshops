# Soluciones · 14

Los ficheros del final del ejercicio: [`router.nft`](router.nft) (el del 10 con `@admins` y sin el 8443) y [`srv.nft`](srv.nft) (el del 07 sin el 8443). El firewall de `pc1` y la configuración de nginx son los de la carpeta del ejercicio. `bash scripts/escenario.sh 14` lo carga todo.

**1.** [`pc2.nft`](pc2.nft) es el de `pc1` sin la línea del SSH: `pc2` no ofrece nada, así que solo entran las respuestas a lo que inicia y el ping.

```console
$ podman cp exercises/14-zero-trust/solution/pc2.nft rl-pc2:/etc/pc2.nft
$ podman exec rl-pc2 nft -f /etc/pc2.nft
$ podman exec rl-pc2 ping -c1 -W2 10.10.2.10 | grep received
1 packets transmitted, 1 received, 0% packet loss, time 0ms
```

Si nada escucha, hoy no cambia nada para `pc3`: los puertos pasan de `closed` a `filtered`. Lo que gana es para mañana: si alguien arranca un servicio en `pc2` para una prueba, o un programa malicioso abre un puerto para que entren, desde la LAN no se ve. La política *drop* protege también de los errores que aún no se han cometido.

**2.** La petición se genera en `pc1` y la firma la CA, en `pc2`, como en el 07:

```console
$ podman exec rl-pc1 openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout /root/luis.key -out /root/luis.csr -subj "/O=Oficina Lab/CN=luis"
$ podman exec rl-pc1 cat /root/luis.csr | podman exec -i rl-pc2 sh -c 'cat > /tmp/luis.csr'
$ podman cp exercises/07-tls-pki/solution/cliente.ext rl-pc2:/root/ca/cliente.ext
$ podman exec rl-pc2 openssl x509 -req -in /tmp/luis.csr -CA /root/ca/ca.crt -CAkey /root/ca/ca.key -days 30 -extfile /root/ca/cliente.ext -out /tmp/luis.crt
Certificate request self-signature ok
subject=O=Oficina Lab, CN=luis
$ podman exec rl-pc2 cat /tmp/luis.crt | podman exec -i rl-pc1 sh -c 'cat > /root/luis.crt'
$ podman exec rl-pc1 curl -s -o /dev/null -w '%{http_code}\n' --cert /root/luis.crt --key /root/luis.key https://www.oficina.lab/admin/
403
```

Un 403 y no un 400: el certificado es válido (`$ssl_client_verify` vale `SUCCESS`), así que nginx sabe que es `luis`. Pero el `map` solo deja pasar a `ana`. Autenticado, no autorizado. Para dejarle entrar, la línea del `map` en `/etc/nginx/http.d/oficina.conf` de `srv`:

```console
$ podman exec rl-srv sed -i 's/CN=ana,/CN=(ana|luis),/' /etc/nginx/http.d/oficina.conf
$ podman exec rl-srv nginx -s reload
$ podman exec rl-pc1 curl -s -o /dev/null -w '%{http_code}\n' --cert /root/luis.crt --key /root/luis.key https://www.oficina.lab/admin/
200
```

Con mucha gente, la lista no va en la configuración: se usa un campo del certificado que diga el grupo (`OU=admins`) o se pregunta a un directorio.

**3.** La clave de `ana` en casa se genera en `web` y no sale de ahí; solo viajan la petición y el certificado:

```console
$ podman exec rl-web openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout /root/ana.key -out /root/ana.csr -subj "/O=Oficina Lab/CN=ana"
$ podman exec rl-web cat /root/ana.csr | podman exec -i rl-pc2 sh -c 'cat > /tmp/ana-casa.csr'
$ podman exec rl-pc2 openssl x509 -req -in /tmp/ana-casa.csr -CA /root/ca/ca.crt -CAkey /root/ca/ca.key -days 30 -extfile /root/ca/cliente.ext -out /tmp/ana-casa.crt
Certificate request self-signature ok
subject=O=Oficina Lab, CN=ana
$ podman exec rl-pc2 cat /tmp/ana-casa.crt | podman exec -i rl-web sh -c 'cat > /root/ana.crt'
$ podman exec rl-web curl -s --cacert /root/oficina-ca.crt --resolve www.oficina.lab:443:198.51.100.2 --cert /root/ana.crt --key /root/ana.key https://www.oficina.lab/admin/
Panel de administración de srv
$ podman exec rl-web curl -s -o /dev/null -w '%{http_code}\n' --cacert /root/oficina-ca.crt --resolve www.oficina.lab:443:198.51.100.2 https://www.oficina.lab/admin/
403
```

Llega por el DNAT del 443 del ejercicio 04: el panel está en internet, pero detrás de la identidad. Es lo que hacen los productos ZTNA: en lugar de meter el portátil entero en la red (VPN), dan acceso a **una aplicación** y comprueban la identidad en cada petición. Para que sea más seguro que la VPN, y no menos, hace falta:

- **Que la clave no se pueda copiar:** en un equipo real va en un chip (TPM, tarjeta o llave de seguridad), no en un fichero.
- **Revocar rápido:** certificados de vida corta o una lista de revocación (CRL u OCSP) que nginx consulte (`ssl_crl`).
- **Mirar el estado del equipo**, no solo a la persona: que esté actualizado y con el antivirus en marcha. Es lo que añade FortiClient al ZTNA de FortiGate.
- **Vigilar la puerta:** nginx ahora está en internet para el panel; los límites del 05, el IDS del 11 y unos registros con el nombre del certificado.
