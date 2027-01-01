# Problemas frecuentes

> Lo que suele fallar en este taller y cómo arreglarlo. Lo de Podman, las redes y los equipos está en los [problemas frecuentes de Redes Linux](../../../redes-linux/docs/md/troubleshooting.md).

## El laboratorio

### `podman build` de `rl-sec` falla con `localhost/rl-net:1: image not known`

La imagen de este taller parte de la de Redes Linux. Constrúyela primero:

```console
$ podman build -t localhost/rl-net:1 ../redes-linux/rl-net/
```

### Los equipos no tienen `nmap`

Se crearon con la imagen de Redes Linux (`rl-net:1`), por ejemplo con `../redes-linux/scripts/escenario.sh`. Usa siempre los scripts de este taller (`bash scripts/escenario.sh oficina`), que crean los equipos con `rl-sec:1`.

## Capturas

### `pkill tcpdump` no para la captura

En Ubuntu, el perfil de AppArmor de `tcpdump` del sistema también se aplica al `tcpdump` de dentro del contenedor, y no le deja recibir señales: `pkill` no da error, pero la captura sigue viva (`ps` la sigue mostrando). Por eso las guías usan `tcpdump -c N`, que se para sola al llegar a N paquetes. Si se te queda una colgada, se va al borrar el equipo, o con `bash scripts/escenario.sh NN`.

### La lectura de la captura sale vacía

- Si lanzas el escaneo antes de que `tcpdump` esté escuchando, se pierden los primeros paquetes y la captura se queda esperando los que faltan para llegar a `-c N`. Por eso las guías lanzan el escaneo en segundo plano con `sleep 2` y la captura en primer plano.
- Si es de `nflog:1` y sigue vacía, puede que otra captura de `nflog:1` siga viva (ver arriba) y se quede con los paquetes: solo una puede leer cada canal. Comprueba con `podman exec rl-srv ps` y reconstruye el escenario.

## nmap

### `mass_dns: warning: Unable to determine any DNS servers`

`nmap` intenta poner nombre a cada IP con DNS inverso, y los equipos del laboratorio no tienen `/etc/resolv.conf`. Es solo un aviso, pero ensucia la salida: usa siempre `-n`.

### `nmap -sn` desde fuera ve equipos que no existen

Es el hallazgo del paso 3 del 01: la regla DNAT del router traduce **cualquier** destino en el puerto 80, y la sonda ACK al 80 de `nmap -sn` recibe respuesta de `srv`. Usa `-PE` (solo ping) o corrige la regla con `ip daddr 198.51.100.2`.

### El escaneo tarda mucho

Contra un equipo con firewall (`policy drop`), `nmap` espera y repite cada sonda: `-p-` pasa de medio segundo a casi dos minutos. Escanea solo los puertos que necesitas (`-p 22,80`) o los 1000 habituales (sin `-p`).

## nftables

### `Error: Could not process rule: No such file or directory`

El número (*handle*) de la regla, la tabla o la cadena no existe. Los *handles* cambian cada vez que borras y creas reglas: míralos justo antes con `nft -a list chain inet filtro entrada`.

### El log del firewall no sale en `dmesg` ni en `journalctl`

Dentro de un contenedor (otro espacio de red), el kernel no escribe en su log lo que apunta `log`. Usa `log … group 1` y léelo con `tcpdump -ni nflog:1` (ejercicio 02, paso 6).

### He bloqueado una IP y sus conexiones siguen funcionando

Las conexiones ya abiertas se aceptan en `ct state established,related accept`, antes de llegar a tu regla. Bórralas de la tabla: `conntrack -D -s IP` (ejercicio 05, paso 6).

## SSH

### `Host key verification failed`

El cliente no conoce la clave de host del servidor (o ha cambiado) y no puede preguntarte porque no hay terminal. Comprueba la huella y añádela a `~/.ssh/known_hosts` (ejercicio 06, paso 3). Si ha **cambiado**, averigua por qué antes de borrar la vieja.

### `Permission denied (publickey)` con la clave correcta

`sshd` ignora `authorized_keys` si los permisos son flojos: `~/.ssh` debe ser `700` y `authorized_keys` `600`, del propio usuario. Una cuenta bloqueada (`!` en `/etc/shadow`, lo que deja `adduser -D`) tampoco entra con clave en Alpine: `echo 'ana:*' | chpasswd -e`.

### El túnel se abre pero la conexión se corta (`Connection reset by peer`)

`sshd` rechaza el destino: `AllowTcpForwarding no` (lo que trae Alpine) o un destino que no está en `PermitOpen`. Mira `sshd -T -C user=U,host=H,addr=IP`. Después de cambiar la configuración, cierra el túnel y ábrelo de nuevo: el viejo sigue con la configuración anterior.

## TLS

### `unable to get local issuer certificate`

El cliente no confía en la CA que firmó el certificado, o el servidor no envía la intermedia. `openssl s_client … -showcerts` enseña la cadena que llega.

### `no alternative certificate subject name matches`

El certificado no vale para el nombre (o la IP) que has pedido. Mira su `subjectAltName` con `openssl x509 -noout -ext subjectAltName`.

### He cambiado el certificado y el servidor sigue con el viejo

El servidor lo leyó al arrancar. Reinícialo (`pkill -f 'openssl-listen:443,'` y vuelve a lanzar `socat`), y comprueba lo que **sirve** con `openssl s_client`, no el archivo.
