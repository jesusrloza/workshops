# 06 · SSH a fondo

> **Objetivo:** administrar los servidores de la oficina por SSH sin abrir una puerta nueva a los atacantes. Montarás un servidor SSH en `srv`, verás lo fácil que es adivinar una contraseña, la cambiarás por claves, comprobarás la identidad del servidor, endurecerás `sshd`, abrirás un túnel a un panel que solo escucha en local y entrarás en la LAN desde internet a través de un **bastión**.

![Ana, desde casa (web), entra con ssh -J: la primera conexión va a la IP pública del router, que la traduce a srv, el bastión de la DMZ; la segunda va de srv a pc1 por el 22, la única casilla de la DMZ a la LAN. La clave privada se queda en casa; el atacante solo ve un SSH que pide clave](../../docs/assets/diagrams/ssh-bastion.svg)

Sigues con la oficina del 05. Hasta ahora la has administrado con `podman exec`, que en una red real no existe: lo que hay es SSH. SSH es la puerta de administración de casi cualquier servidor Linux, y por eso es de lo primero que busca un atacante. Un SSH mal puesto es la forma más directa de perder un servidor; uno bien puesto es la forma más segura de llegar a él.

## Antes de empezar

```console
$ bash exercises/06-ssh/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 05` reconstruye la oficina con los firewalls del 05.

## Pasos

### Paso 1 — Un servidor SSH en srv

La imagen trae OpenSSH, pero el servidor (`sshd`) no está arrancado. Necesita sus **claves de host**, que son su identidad, y un usuario con el que entrar: `ana`, la administradora, con una contraseña de las que se usan de verdad.

```console
$ podman exec -it rl-srv sh
srv:/# ssh-keygen -A
ssh-keygen: generating new host keys: RSA ECDSA ED25519 
srv:/# adduser -D -s /bin/sh ana
srv:/# echo 'ana:verano2026' | chpasswd
chpasswd: password for 'ana' changed
srv:/# /usr/sbin/sshd
srv:/# ss -tlnp | grep :22
LISTEN 0      128                             0.0.0.0:22        0.0.0.0:*    users:(("sshd",pid=33,fd=6)) 
LISTEN 0      128                                [::]:22           [::]:*    users:(("sshd",pid=33,fd=7)) 
```

`sshd` escucha, pero los dos firewalls lo tapan: el de host de `srv` (02) y la casilla LAN → DMZ del router (03). Ábrelo, de momento solo para la oficina. En `srv`, la regla va **delante del `log`**: mira su *handle*, e `insert … position` la pone justo antes.

```console
srv:/# nft -a list chain inet filtro entrada
table inet filtro {
	chain entrada { # handle 1
		type filter hook input priority filter; policy drop;
		ct state established,related accept # handle 2
		ct state invalid drop # handle 3
		iifname "lo" accept # handle 4
		icmp type echo-request accept # handle 5
		meta l4proto ipv6-icmp accept # handle 6
		tcp dport { 53, 80, 443 } accept # handle 8
		udp dport 53 accept # handle 9
		log prefix "srv-descarta " group 1 # handle 10
	}
}
srv:/# nft insert rule inet filtro entrada position 10 ip saddr 10.10.1.0/24 tcp dport 22 accept
srv:/# exit
$ podman exec rl-router nft add rule inet filtro lan_dmz tcp dport 22 accept
```

Mira el servicio como lo vería alguien de la oficina con malas intenciones. El script `ssh-auth-methods` de `nmap` pregunta qué formas de entrar acepta:

```console
$ podman exec rl-pc3 nmap -n -p 22 --script ssh-auth-methods 10.10.2.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-10 01:28 +0000
Nmap scan report for 10.10.2.10
Host is up (0.000065s latency).

PORT   STATE SERVICE
22/tcp open  ssh
| ssh-auth-methods: 
|   Supported authentication methods: 
|     publickey
|     password
|_    keyboard-interactive

Nmap done: 1 IP address (1 host up) scanned in 0.27 seconds
```

Acepta claves (`publickey`) y contraseñas (`password` y `keyboard-interactive`, que también acaba pidiendo una contraseña).

### Paso 2 — Adivinar una contraseña

Si acepta contraseñas, se pueden probar. Es un **ataque de fuerza bruta**, o de diccionario si las contraseñas salen de una lista de las más usadas. Prueba desde `pc3` con un usuario y cuatro contraseñas:

```console
$ podman exec -it rl-pc3 sh
pc3:/# echo ana > /tmp/usuarios
pc3:/# printf '%s\n' 123456 password oficina verano2026 > /tmp/claves
pc3:/# nmap -n -p 22 --script ssh-brute --script-args userdb=/tmp/usuarios,passdb=/tmp/claves 10.10.2.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-10 01:28 +0000
NSE: [ssh-brute] Trying username/password pair: ana:ana
NSE: [ssh-brute] Trying username/password pair: ana:123456
NSE: [ssh-brute] Trying username/password pair: ana:password
NSE: [ssh-brute] Trying username/password pair: ana:oficina
NSE: [ssh-brute] Trying username/password pair: ana:verano2026
Nmap scan report for 10.10.2.10
Host is up (0.000052s latency).

PORT   STATE SERVICE
22/tcp open  ssh
| ssh-brute: 
|   Accounts: 
|     ana:verano2026 - Valid credentials
|_  Statistics: Performed 5 guesses in 1 seconds, average tps: 5.0
pc3:/# exit
```

```anatomia
nmap -n -p 22 --script ssh-brute --script-args userdb=/tmp/usuarios,passdb=/tmp/claves 10.10.2.10
nmap → el escáner de puertos
-n -p 22 → sin resolver nombres y solo el puerto 22
--script ssh-brute → ejecuta un script NSE que prueba contraseñas contra el SSH
--script-args → pasa argumentos a los scripts
userdb=/tmp/usuarios → archivo con los usuarios a probar
passdb=/tmp/claves → archivo con las contraseñas a probar
10.10.2.10 → el objetivo, `srv`
```

Cinco intentos en un segundo. Aquí la lista es corta porque ya sabías la respuesta. Las listas de verdad tienen millones de contraseñas filtradas, y «estación + año» está en todas. Por internet, cualquier SSH con contraseñas recibe miles de intentos al día: es ruido de fondo. Fíjate en el primer intento, `ana:ana`: el usuario como contraseña también se prueba siempre.

Una contraseña larga y única ayuda, y los límites del 05 frenan el ritmo. Pero la solución de fondo es **dejar de aceptar contraseñas**.

### Paso 3 — Entrar con una clave

Con una clave, `ana` demuestra quién es firmando un reto con su **clave privada**, que nunca sale de su equipo. El servidor solo guarda la **clave pública**, que no sirve para entrar. No hay nada que adivinar ni nada que robar en el servidor. Crea un par de claves en `pc1`, el equipo de `ana` en la oficina:

```console
$ podman exec rl-pc1 ssh-keygen -t ed25519 -N '' -C ana@pc1 -f /root/.ssh/id_ed25519
Generating public/private ed25519 key pair.
Created directory '/root/.ssh'.
Your identification has been saved in /root/.ssh/id_ed25519
Your public key has been saved in /root/.ssh/id_ed25519.pub
The key fingerprint is:
SHA256:vBK5MUQd3O8b5TqbD1M9roz2RKi+jWAdwbAyv08Q+eI ana@pc1
The key's randomart image is:
+--[ED25519 256]--+
|      .+.o       |
|     .  B .      |
|     o.+ o .     |
|     .+oo . o .. |
|      =+So o +...|
|      .==.o +.o .|
|      oE.+  o= . |
|      ..= o.B+.  |
|         =oo+B.  |
+----[SHA256]-----+
$ podman exec rl-pc1 cat /root/.ssh/id_ed25519.pub
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOOvQ/o4Utm67ZBVl8agelvfS5PTE+ejUt07LKDy3NGg ana@pc1
```

```anatomia
podman exec rl-pc1 ssh-keygen -t ed25519 -N '' -C ana@pc1 -f /root/.ssh/id_ed25519
podman exec rl-pc1 → corre en `rl-pc1`
ssh-keygen → genera un par de claves: privada y pública
-t ed25519 → el tipo de clave: Ed25519, corta y moderna
-N '' → contraseña de la clave vacía (en el taller no hay quien la teclee)
-C ana@pc1 → comentario que queda al final de la clave pública, para saber de quién es
-f /root/.ssh/id_ed25519 → archivo de salida; la pública se guarda con el mismo nombre más `.pub`
```

`-N ''` deja la clave **sin frase de paso** para que el laboratorio vaya rápido. En tu portátil, ponle una: si te roban el archivo, la frase es lo que impide usarlo (reto 2).

La clave pública va en `~/.ssh/authorized_keys` de `ana` en `srv`, con permisos estrictos: `sshd` ignora el archivo si otros pueden escribir en él. Normalmente esto lo hace `ssh-copy-id ana@srv.oficina.lab`, que entra con la contraseña una última vez. Aquí la copias con `podman`:

```console
$ podman exec rl-pc1 cat /root/.ssh/id_ed25519.pub | podman exec -i rl-srv sh -c 'install -d -o ana -g ana -m 700 /home/ana/.ssh && cat >> /home/ana/.ssh/authorized_keys && chown ana:ana /home/ana/.ssh/authorized_keys && chmod 600 /home/ana/.ssh/authorized_keys'
$ podman exec rl-pc1 ssh ana@srv.oficina.lab hostname
Host key verification failed.
```

```anatomia
podman exec rl-pc1 cat /root/.ssh/id_ed25519.pub | podman exec -i rl-srv sh -c 'install -d -o ana -g ana -m 700 /home/ana/.ssh && cat >> /home/ana/.ssh/authorized_keys && chown ana:ana /home/ana/.ssh/authorized_keys && chmod 600 /home/ana/.ssh/authorized_keys'
podman exec rl-pc1 cat /root/.ssh/id_ed25519.pub → imprime la clave pública de `pc1`
| podman exec -i rl-srv → la tubería la entrega a `rl-srv`; `-i` deja abierta su entrada estándar
install -d -o ana -g ana -m 700 /home/ana/.ssh → crea la carpeta `.ssh` con dueño `ana` y permisos 700 (solo ella)
&& cat >> /home/ana/.ssh/authorized_keys → añade la clave recibida al final de la lista de claves autorizadas
&& chown ana:ana → deja el archivo a nombre de `ana`
&& chmod 600 → solo `ana` puede leerlo y escribirlo; sshd lo exige
```

Ahora es `ssh` quien desconfía: **no conoce a `srv`**. La autenticación va en los dos sentidos. Tú demuestras quién eres con tu clave, y el servidor demuestra quién es con su clave de host, la que creó `ssh-keygen -A`. Si `ssh` aceptara cualquier clave de host, alguien en medio (el ARP falso del 13, un DNS falso) podría hacerse pasar por `srv` y quedarse con lo que escribes. En una terminal, `ssh` te enseñaría la **huella** (*fingerprint*) de la clave y te preguntaría si te fías. Casi todo el mundo contesta `yes` sin mirar.

Mírala de verdad: pide la clave a la red, y compárala con la que `srv` tiene en disco, que se consulta por un camino de confianza (la consola, el panel de la nube, o aquí `podman`):

```console
$ podman exec -it rl-pc1 sh
pc1:/# ssh-keyscan -t ed25519 srv.oficina.lab > /tmp/srv.pub
pc1:/# ssh-keygen -lf /tmp/srv.pub
256 SHA256:m6UD/Bze/JPkwr+EHDARmvRBST7Te5oJfCOkmZontX0 srv.oficina.lab (ED25519)
pc1:/# exit
$ podman exec rl-srv ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
256 SHA256:m6UD/Bze/JPkwr+EHDARmvRBST7Te5oJfCOkmZontX0 root@srv (ED25519)
```

Coinciden. Ahora sí, a `known_hosts`, y a entrar:

```console
$ podman exec rl-pc1 sh -c 'cat /tmp/srv.pub >> /root/.ssh/known_hosts'
$ podman exec rl-pc1 ssh ana@srv.oficina.lab 'hostname; id'
srv
uid=1000(ana) gid=1000(ana) groups=1000(ana)
```

Sin contraseña. Si algún día `srv` presenta otra clave, `ssh` se negará a conectar con un aviso enorme (`REMOTE HOST IDENTIFICATION HAS CHANGED`). Puede ser que se reinstaló el servidor, o puede ser un ataque. No lo borres sin saber cuál de las dos.

### Paso 4 — Endurecer sshd

Con la clave funcionando, cierra lo demás. La configuración de `sshd` admite archivos sueltos en `/etc/ssh/sshd_config.d/`, que es mejor que tocar el original (sobrevive a las actualizaciones). Escríbelo en `srv`:

```console
$ podman exec -it rl-srv sh
srv:/# printf '%s\n' 'PermitRootLogin no' 'PasswordAuthentication no' 'KbdInteractiveAuthentication no' 'AllowUsers ana' 'MaxAuthTries 3' 'LoginGraceTime 20' > /etc/ssh/sshd_config.d/10-oficina.conf
srv:/# sshd -t
srv:/# sshd -T | grep -E '^(permitrootlogin|passwordauthentication|kbdinteractiveauthentication|allowusers|maxauthtries|logingracetime) '
logingracetime 20
maxauthtries 3
permitrootlogin no
passwordauthentication no
kbdinteractiveauthentication no
allowusers ana
srv:/# kill -HUP $(cat /run/sshd.pid)
srv:/# exit
```

| Opción | Qué hace |
|---|---|
| `PermitRootLogin no` | `root` no entra por SSH. Se entra como uno mismo, y queda constancia de quién fue |
| `PasswordAuthentication no` y `KbdInteractiveAuthentication no` | Solo claves: las dos formas de pedir contraseña, cerradas |
| `AllowUsers ana` | Solo entra quien está en la lista; una cuenta de servicio con clave olvidada, no |
| `MaxAuthTries 3` | Corta la conexión al tercer intento fallido |
| `LoginGraceTime 20` | 20 segundos para autenticarse, en lugar de 120: menos conexiones a medias ocupando sitio |

`sshd -t` comprueba la sintaxis **antes** de aplicarla: un error en `sshd_config` y un reinicio pueden dejarte fuera del servidor. `sshd -T` enseña la configuración efectiva, con todo lo que no has escrito a su valor por defecto. `kill -HUP` la recarga sin cortar las sesiones abiertas. En un servidor con systemd sería `systemctl reload sshd`. Y en un servidor remoto, mantén una sesión abierta mientras pruebas la nueva desde otra: si te equivocas, aún estás dentro.

Repite el ataque:

```console
$ podman exec rl-pc3 nmap -n -p 22 --script ssh-auth-methods,ssh-brute --script-args userdb=/tmp/usuarios,passdb=/tmp/claves 10.10.2.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-10 01:28 +0000
Nmap scan report for 10.10.2.10
Host is up (0.000052s latency).

PORT   STATE SERVICE
22/tcp open  ssh
| ssh-auth-methods: 
|   Supported authentication methods: 
|_    publickey
|_ssh-brute: Password authentication not allowed

Nmap done: 1 IP address (1 host up) scanned in 0.18 seconds
$ podman exec rl-pc1 ssh -o PubkeyAuthentication=no ana@srv.oficina.lab hostname
ana@srv.oficina.lab: Permission denied (publickey).
$ podman exec rl-pc1 ssh ana@srv.oficina.lab hostname
srv
$ podman exec rl-pc1 ssh root@srv.oficina.lab hostname
root@srv.oficina.lab: Permission denied (publickey).
```

El diccionario ya no tiene nada que probar. Sin clave no entra nadie, ni siquiera `ana` con su contraseña correcta, y `root` tampoco con la clave de `ana`.

### Paso 5 — Un túnel hasta un panel local

Muchos servicios de administración escuchan solo en `127.0.0.1`: un panel web, una base de datos, el puerto de métricas. Así no se ven desde la red. `srv` tiene uno:

```console
$ podman exec -it rl-srv sh
srv:/# mkdir -p /panel && echo "Panel de administración de srv" > /panel/index.html && httpd -p 127.0.0.1:8080 -h /panel
srv:/# ss -tln | grep 8080
LISTEN 0      9                             127.0.0.1:8080      0.0.0.0:*   
srv:/# exit
$ podman exec rl-pc1 curl -sS --max-time 2 http://10.10.2.10:8080/
curl: (28) Connection timed out after 2002 milliseconds
```

Desde `pc1` no se llega: el router no deja pasar el 8080 y, aunque lo dejara, el panel no escucha en la red. Un **túnel local** (`-L`) lo arregla: `ssh` abre el puerto 8080 en `pc1`, y lo que entra por él viaja cifrado dentro de la conexión SSH hasta `srv`, que lo entrega en `127.0.0.1:8080`. `-f -N` deja el túnel en segundo plano sin abrir una shell.

```console
$ podman exec rl-pc1 ssh -f -N -L 8080:127.0.0.1:8080 ana@srv.oficina.lab
$ podman exec rl-pc1 curl -sS --max-time 3 http://127.0.0.1:8080/
curl: (56) Recv failure: Connection reset by peer
```

```anatomia
podman exec rl-pc1 ssh -f -N -L 8080:127.0.0.1:8080 ana@srv.oficina.lab
podman exec rl-pc1 ssh → abre una conexión SSH desde `pc1`
-f → pasa a segundo plano una vez autenticado
-N → no ejecuta ningún comando remoto: la conexión solo sirve para el túnel
-L 8080:127.0.0.1:8080 → reenvío **local**: el puerto 8080 de `pc1` sale por el túnel y llega al `127.0.0.1:8080` *visto desde* el servidor
ana@srv.oficina.lab → usuario y servidor SSH al otro extremo
```

El túnel se abre, pero `srv` rechaza cada conexión que viaja por él. Alpine trae `AllowTcpForwarding no`, y es una buena decisión: un túnel **se salta el firewall**. Para el router, solo hay una conexión SSH de `pc1` a `srv`; lo que va dentro no lo ve. Con túneles abiertos a cualquier destino, quien tenga una cuenta en `srv` llega a todo lo que `srv` alcanza. Así que se permiten **solo a quien los necesita y solo hacia donde hacen falta**, con un bloque `Match`:

```console
$ podman exec -it rl-srv sh
srv:/# sshd -T -C user=ana,host=pc1,addr=10.10.1.10 | grep -E '^(allowtcpforwarding|permitopen)'
allowtcpforwarding no
permitopen any
srv:/# printf '%s\n' '' 'Match User ana' '	AllowTcpForwarding local' '	PermitOpen 127.0.0.1:8080' >> /etc/ssh/sshd_config.d/10-oficina.conf
srv:/# sshd -t && kill -HUP $(cat /run/sshd.pid)
srv:/# sshd -T -C user=ana,host=pc1,addr=10.10.1.10 | grep -E '^(allowtcpforwarding|permitopen)'
allowtcpforwarding local
permitopen 127.0.0.1:8080
srv:/# exit
```

`sshd -T -C` calcula la configuración para una conexión concreta, con los `Match` aplicados. `local` permite `-L` pero no `-R` (el túnel inverso, que abriría un puerto en `srv` hacia fuera). `PermitOpen` es la lista de destinos permitidos. El túnel que ya tenías abierto sigue con la configuración vieja: ciérralo y ábrelo de nuevo, con un segundo destino para comprobar la lista:

```console
$ podman exec rl-pc1 pkill -f 'ssh -f -N'
$ podman exec rl-pc1 ssh -f -N -L 8080:127.0.0.1:8080 -L 8081:198.51.100.80:80 ana@srv.oficina.lab
$ podman exec rl-pc1 curl -s http://127.0.0.1:8080/
Panel de administración de srv
$ podman exec rl-pc1 curl -sS --max-time 3 http://127.0.0.1:8081/
curl: (56) Recv failure: Connection reset by peer
```

El panel, sí. La web de internet a través de `srv`, no: no está en `PermitOpen`. Deja el túnel abierto: el check lo usa.

### Paso 6 — Un bastión para entrar desde fuera

`ana` teletrabaja. Desde su casa (en el laboratorio hace ese papel `web`, en internet) tiene que llegar a `pc1`, en la LAN. Publicar el SSH de cada equipo sería multiplicar la superficie de ataque. Lo habitual es **un solo punto de entrada**, un **bastión** en la DMZ, endurecido y vigilado, y desde él a lo de dentro. `srv` ya tiene lo necesario. Hacen falta cuatro piezas de red:

```console
$ podman exec rl-router nft add rule ip nat prerouting ip daddr 198.51.100.2 tcp dport 22 dnat to 10.10.2.10
$ podman exec rl-srv nft -a list chain inet filtro entrada | grep 'dport 22'
		ip saddr 10.10.1.0/24 tcp dport 22 accept # handle 11
$ podman exec rl-srv nft replace rule inet filtro entrada handle 11 tcp dport 22 accept
$ podman exec -it rl-router sh
router:/# nft add chain inet filtro dmz_lan
router:/# nft add rule inet filtro dmz_lan ip saddr 10.10.2.10 tcp dport 22 accept
router:/# nft add element inet filtro zonas '{ "dmz" . "lan" : jump dmz_lan }'
router:/# exit
```

1. El **DNAT** del 22 de la IP pública a `srv`, como la web en el 04. La casilla internet → DMZ ya acepta lo publicado (con el ritmo por IP del 05 delante).
2. El firewall de `srv` acepta el 22 de cualquier origen. Quién llega lo decide ahora el router.
3. Una casilla nueva en la matriz del 03, **DMZ → LAN**, que estaba vacía a propósito. Solo para el bastión y solo hacia el 22: si `srv` cae, el atacante no gana acceso a toda la LAN, solo a puertos SSH que piden clave.

Falta el SSH de `pc1`, con `ana` sin contraseña (`*` en `/etc/shadow`: la cuenta existe y puede usar claves, pero no hay contraseña que valga), y la clave de casa autorizada en los dos equipos:

```console
$ podman exec -it rl-pc1 sh
pc1:/# ssh-keygen -A
ssh-keygen: generating new host keys: RSA ECDSA ED25519 
pc1:/# adduser -D -s /bin/sh ana
pc1:/# echo 'ana:*' | chpasswd -e
chpasswd: password for 'ana' changed
pc1:/# install -d -o ana -g ana -m 700 /home/ana/.ssh
pc1:/# /usr/sbin/sshd
pc1:/# exit
$ podman exec rl-web ssh-keygen -q -t ed25519 -N '' -C ana@casa -f /root/.ssh/id_ed25519
$ podman exec rl-web cat /root/.ssh/id_ed25519.pub | podman exec -i rl-srv sh -c 'cat >> /home/ana/.ssh/authorized_keys'
$ podman exec rl-web cat /root/.ssh/id_ed25519.pub | podman exec -i rl-pc1 sh -c 'cat >> /home/ana/.ssh/authorized_keys && chown ana:ana /home/ana/.ssh/authorized_keys && chmod 600 /home/ana/.ssh/authorized_keys'
```

Ahora, desde casa. Las claves de host se guardan como en el paso 3; aquí, para abreviar, sin comparar las huellas (la de `pc1` se pide a través del bastión, que es quien la ve):

```console
$ podman exec rl-web sh -c 'ssh-keyscan -t ed25519 198.51.100.2 >> /root/.ssh/known_hosts'
$ podman exec rl-web ssh ana@198.51.100.2 hostname
srv
$ podman exec rl-web sh -c 'ssh ana@198.51.100.2 ssh-keyscan -t ed25519 10.10.1.10 >> /root/.ssh/known_hosts'
$ podman exec rl-web ssh -J ana@198.51.100.2 ana@10.10.1.10 hostname
channel 0: open failed: administratively prohibited: open failed
stdio forwarding failed
Connection closed by UNKNOWN port 65535
```

```anatomia
podman exec rl-web ssh -J ana@198.51.100.2 ana@10.10.1.10 hostname
podman exec rl-web ssh → SSH desde `rl-web`
-J ana@198.51.100.2 → salto (*jump host*): primero se conecta a esa máquina intermedia, y desde ella al destino
ana@10.10.1.10 → el destino final, al que solo se llega a través del salto
hostname → el comando que corre en el destino y muestra su nombre
```

`-J` (*ProxyJump*) le pide al bastión un túnel hasta `10.10.1.10:22`, y `PermitOpen` solo deja el panel. Es la lista del paso 5 haciendo su trabajo. Añade el 22 de cualquier equipo:

```console
$ podman exec rl-srv sh -c "sed -i 's/PermitOpen 127.0.0.1:8080$/& *:22/' /etc/ssh/sshd_config.d/10-oficina.conf && sshd -t && kill -HUP \$(cat /run/sshd.pid)"
$ podman exec rl-srv cat /etc/ssh/sshd_config.d/10-oficina.conf
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
AllowUsers ana
MaxAuthTries 3
LoginGraceTime 20

Match User ana
	AllowTcpForwarding local
	PermitOpen 127.0.0.1:8080 *:22
$ podman exec rl-web ssh -J ana@198.51.100.2 ana@10.10.1.10 'hostname; id'
pc1
uid=1000(ana) gid=1000(ana) groups=1000(ana)
$ podman exec rl-srv ls -a /home/ana/.ssh
.
..
authorized_keys
```

```anatomia
podman exec rl-srv sh -c "sed -i 's/PermitOpen 127.0.0.1:8080$/& *:22/' /etc/ssh/sshd_config.d/10-oficina.conf && sshd -t && kill -HUP \$(cat /run/sshd.pid)"
podman exec rl-srv sh -c → una shell en `rl-srv` que ejecuta lo que va entre comillas dobles
sed -i 's/PermitOpen 127.0.0.1:8080$/& *:22/' → edita el archivo en su sitio: al final de la línea `PermitOpen 127.0.0.1:8080` (`$`) añade ` *:22`; `&` es lo que coincidió
/etc/ssh/sshd_config.d/10-oficina.conf → el archivo de configuración a editar
&& sshd -t → comprueba que la configuración es válida antes de aplicarla
&& kill -HUP → manda la señal HUP: el servidor relee su configuración sin cortar sesiones
\$(cat /run/sshd.pid) → el PID de sshd, leído de su archivo; la `\` evita que lo expanda la shell de fuera
```

Dentro. Lo importante es **dónde está la clave**: con `-J`, la conexión con `pc1` se cifra y se autentica de punta a punta, desde casa. El bastión solo pasa bytes que no puede leer, y en él no hay ninguna clave privada, solo `authorized_keys`. Si alguien toma el bastión, no encuentra con qué saltar a la LAN. La alternativa antigua, entrar en el bastión y desde allí hacer otro `ssh`, obliga a dejar la clave en el bastión o a reenviar el agente (`ssh -A`), y quien sea `root` en el bastión puede usar ese agente mientras estés conectado. Usa `-J`.

¿Y el atacante? Ve un SSH que solo acepta claves:

```console
$ podman exec rl-atacante ssh -o StrictHostKeyChecking=accept-new ana@198.51.100.2 hostname
Warning: Permanently added '198.51.100.2' (ED25519) to the list of known hosts.
ana@198.51.100.2: Permission denied (publickey).
```

> **Del laboratorio a FortiGate.** FortiGate también se administra por SSH, y las mismas ideas tienen su nombre:
>
> | FortiGate | Aquí |
> |---|---|
> | `set allowaccess ssh` solo en la interfaz de gestión, nunca en la `wan` | El 22 abierto solo donde hace falta (paso 1, paso 6) |
> | *Trusted hosts* del administrador | El reto 3: el SSH publicado, solo desde la IP de casa |
> | Administradores con clave pública (`set ssh-public-key1`) | `authorized_keys` (paso 3) |
> | `config system global` → `set admin-lockout-threshold` | `MaxAuthTries` y el ritmo por IP del 05 |
> | VPN SSL o IPsec para teletrabajo | El bastión con `-J`; la VPN llega en el 08 |
>
> En la práctica, el acceso remoto suele ir **por VPN**, y el SSH solo se publica dentro de ella. Un bastión publicado es razonable cuando solo acepta claves, como aquí, y mejor aún con certificados de corta duración (reto 4).

### Paso 7 — Guardar la configuración

```console
$ podman cp rl-srv:/etc/ssh/sshd_config.d/10-oficina.conf exercises/06-ssh/
$ podman exec rl-router sh -c 'nft list ruleset > /etc/router.nft'
$ podman cp rl-router:/etc/router.nft exercises/06-ssh/router.nft
```

La versión comentada de la configuración de `sshd` está en [`solution/10-oficina.conf`](solution/10-oficina.conf), y las de los firewalls en [`solution/`](solution/).

## Verifica

```console
$ bash exercises/06-ssh/check.sh
```

Comprueba que `sshd` escucha y no acepta contraseñas ni a `root`, que `pc1` entra con su clave, los límites de los túneles y el túnel al panel, el salto por el bastión desde internet, que la LAN sigue cerrada a internet y a la DMZ, y tu archivo de configuración.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Teclear `ssh -J ana@198.51.100.2 ana@10.10.1.10` cansa. Haz que en `web` baste con `ssh pc1-oficina`.
2. ⭐⭐ Ponle una frase de paso a la clave de `pc1`. ¿Qué pasa ahora con un `ssh` que no puede preguntarla (`-o BatchMode=yes`)? Haz que vuelva a funcionar sin quitar la frase.
3. ⭐⭐ El SSH publicado es solo para `ana`, que se conecta siempre desde `198.51.100.80`. Haz que desde cualquier otra IP de internet ni siquiera se vea.
4. ⭐⭐⭐ Con muchas personas y muchos servidores, repartir `authorized_keys` no escala. Crea una autoridad de certificación (CA) de SSH en `pc1`, firma la clave de casa con una validez de una hora, y haz que `srv` acepte cualquier clave firmada por esa CA en lugar de `authorized_keys`.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `~/.ssh/config`, con un bloque `Host` para el bastión y otro para `pc1`. `man ssh_config`: `HostName`, `User`, `ProxyJump`.
- **2.** `ssh-keygen -p` cambia la frase. Quien la recuerda por ti mientras dura la sesión es `ssh-agent`, y `ssh-add` le da la clave.
- **3.** Es una decisión del filtro, en `wan_dmz`, y tiene que ir delante del `accept`. `!=` niega una condición.
- **4.** `ssh-keygen -s` firma (`-I` identidad, `-n` usuarios permitidos, `-V` validez). En `sshd`: `TrustedUserCAKeys`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `Host bastion` con `HostName 198.51.100.2` y `User ana`; `Host pc1-oficina` con `HostName 10.10.1.10`, `User ana` y `ProxyJump bastion`.
- **2.** `ssh-keygen -p -P '' -N 'tu frase' -f /root/.ssh/id_ed25519`; después `eval $(ssh-agent)` y `ssh-add`, en la misma shell que hará los `ssh`.
- **3.** `nft insert rule inet filtro wan_dmz tcp dport 22 ip saddr != 198.51.100.80 drop`.
- **4.** En `pc1`: `ssh-keygen -t ed25519 -f /root/ca-ssh/ca` y `ssh-keygen -s /root/ca-ssh/ca -I ana@casa -n ana -V +1h clave.pub`. El `-cert.pub` resultante va junto a la clave privada de `web`. En `srv`: `ca.pub` en `/etc/ssh/` y `TrustedUserCAKeys` **fuera** del bloque `Match`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Nada que limpiar: el ejercicio 07 parte de esta oficina. Si la apagas o reinicias, `bash scripts/escenario.sh 06` la reconstruye (sin los retos ni el túnel del paso 5).

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `ssh-keygen -A` / `/usr/sbin/sshd` | Crear las claves de host y arrancar el servidor |
| `ssh-keygen -t ed25519 -C COMENTARIO` | Crear un par de claves |
| `ssh-keyscan -t ed25519 HOST` + `ssh-keygen -lf ARCHIVO` | Ver la huella de la clave de un servidor |
| `sshd -t` / `sshd -T` / `sshd -T -C user=U,host=H,addr=IP` | Comprobar la sintaxis / ver la configuración efectiva / la de una conexión concreta |
| `kill -HUP $(cat /run/sshd.pid)` | Recargar `sshd` sin cortar sesiones |
| `nmap --script ssh-auth-methods` / `ssh-brute` | Ver qué formas de entrar acepta / probar contraseñas |
| `ssh -f -N -L PUERTO:DESTINO:PUERTO` | Túnel local, en segundo plano |
| `Match User U` + `AllowTcpForwarding local` + `PermitOpen` | Túneles solo para quien los necesita y hacia donde hacen falta |
| `ssh -J BASTIÓN DESTINO` | Saltar por un bastión sin dejar la clave en él |
