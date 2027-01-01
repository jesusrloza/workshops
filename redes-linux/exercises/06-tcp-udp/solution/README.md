# Soluciones · 06

**1.**
```console
$ podman exec rl-pc1 sysctl net.ipv4.ip_local_port_range
net.ipv4.ip_local_port_range = 32768	60999
```
Cada conexión nueva sale de un puerto distinto de ese rango (en el paso 4 fueron el 58634 y el 60472). Así un mismo cliente puede tener varias conexiones abiertas con el mismo servidor y puerto: lo que identifica cada conexión es la combinación de IPs **y** puertos. Que el puerto sea impredecible también dificulta que un atacante inyecte paquetes falsos en una conexión ajena.

**2.**
```console
$ podman exec rl-srv httpd -p 127.0.0.1:8081 -h /www
$ podman exec rl-srv ss -tln
State  Recv-Q Send-Q Local Address:Port Peer Address:Port
LISTEN 0      9          127.0.0.1:8081      0.0.0.0:*
LISTEN 0      9                  *:80              *:*
$ podman exec rl-pc1 nc -zv -w2 10.10.2.10 8081
nc: connect to 10.10.2.10 port 8081 (tcp) failed: Connection refused
$ podman exec rl-srv curl -s http://127.0.0.1:8081/
Hola desde srv
$ podman exec rl-srv pkill -f 'httpd -p 127.0.0.1:8081'
```
Un servicio que escucha en `127.0.0.1` solo es accesible desde el propio equipo: para el resto de la red, ese puerto está cerrado. Es la forma más simple de no exponer lo que no hace falta (una base de datos que solo usa la aplicación del mismo servidor, un panel de administración). En una auditoría, lo que escucha en `0.0.0.0` o `*` es lo primero que se revisa.

**3.**
```console
$ podman exec rl-router nft add table ip filtro
$ podman exec rl-router nft add chain ip filtro paso '{ type filter hook forward priority 0; }'
$ podman exec rl-router nft add rule ip filtro paso tcp dport 8080 reject with tcp reset
$ podman exec rl-pc1 nc -zv -w2 10.10.2.10 8080
nc: connect to 10.10.2.10 port 8080 (tcp) failed: Connection refused
```
Con `reject with tcp reset`, el router contesta al SYN con un RESET **haciéndose pasar por `srv`**, y desde `pc1` el puerto parece cerrado. No hay forma sencilla de saber que hay un firewall (con `tcpdump -v` en `pc1` se notaría el TTL: el RESET llega con 64, sin restar el salto del router, y una respuesta de `srv` llegaría con 63).

`drop` o `reject`: con `drop` el escaneo es más lento y no das pistas, pero los clientes legítimos que se equivoquen se quedan colgados hasta el *timeout*. Dentro de una red propia suele preferirse `reject`; hacia internet, `drop`. Deja la regla `drop` para el reto 4:

```console
$ podman exec rl-router nft flush chain ip filtro paso
$ podman exec rl-router nft add rule ip filtro paso tcp dport 8080 drop
```

**4.** [`escanea.sh`](escanea.sh):

```bash
#!/bin/bash
# Uso: bash escanea.sh IP PUERTO…   → abierto, cerrado o filtrado
ip=$1; shift
for p in "$@"; do
  timeout 2 bash -c "echo > /dev/tcp/$ip/$p"
  case $? in
    0) echo "$p abierto" ;;
    1) echo "$p cerrado" ;;
    *) echo "$p filtrado" ;;
  esac
done 2>/dev/null
```

```console
$ podman cp exercises/06-tcp-udp/solution/escanea.sh rl-pc1:/root/escanea.sh
$ podman exec rl-pc1 bash /root/escanea.sh 10.10.2.10 79 80 81 8080
79 cerrado
80 abierto
81 cerrado
8080 filtrado
$ podman exec rl-router nft delete table ip filtro
```

- `/dev/tcp/IP/PUERTO` no es un archivo: es una función de bash que abre una conexión TCP al redirigir a esa ruta.
- Si conecta, `echo` termina bien (0). Si recibe un RESET, falla al momento (1). Si no hay respuesta, el `timeout` de busybox lo corta a los 2 segundos y devuelve otro código (143; el `timeout` de GNU devolvería 124). Por eso el `*)`.
- El `2>/dev/null` va al final del bucle, no al comando: el mensaje *Terminated* lo escribe la propia shell del script cuando `timeout` corta al proceso.

`nmap` hace lo mismo, pero sin completar el *handshake* (envía el SYN y, si recibe SYN-ACK, responde con RESET), en paralelo y con muchas más técnicas.
