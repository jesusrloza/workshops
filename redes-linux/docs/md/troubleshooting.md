# Troubleshooting

> Problemas frecuentes y cómo resolverlos. Antes de nada: `bash scripts/doctor.sh` y `bash exercises/NN-*/check.sh --pre`. Para ver de un vistazo cómo está tu red: `bash scripts/topologia.sh`.

## "rootless netns: kill network process: permission denied" al borrar un equipo

```console
$ podman rm -f rl-srv
Error: cleaning up container a042bb149dbb…: removing container a042bb149dbb… network: 1 error occurred:
	* rootless netns: kill network process: permission denied
```

Aparece al borrar el **último** equipo del laboratorio. Podman intenta parar el proceso que mantiene la red de los contenedores rootless y no puede, pero el equipo **sí** se borra: compruébalo con `podman ps -a`. Es inofensivo. `bash scripts/cleanup.sh` lo silencia.

## Después de reiniciar (o de `podman restart`), los equipos no tienen IP

```console
$ podman exec rl-pc1 ip -br addr
lo               UNKNOWN        127.0.0.1/8 ::1/128
eth0@if10        UP             fe80::a83b:28ff:fe59:114e/64
$ podman exec rl-pc1 ping -c1 -W1 10.10.2.10
ping: connect: Network unreachable
```

Las IPs, rutas y ajustes que pones con `ip` y `sysctl` viven en la memoria del equipo, como en un Linux recién arrancado sin configuración guardada. Al reiniciar el contenedor, se pierden. Reconstruye la red tal como queda al final del ejercicio en el que estabas:

```console
$ bash scripts/escenario.sh 04
```

Borra los equipos y redes del taller y los vuelve a crear configurados. Acepta del `03` al `10`. Lo que hicieras en los retos no se reconstruye.

## "Network unreachable" o "100% packet loss": no es lo mismo

| Lo que ves | Qué significa | Dónde mirar |
|---|---|---|
| `ping: connect: Network unreachable` | El equipo **no envió nada**: ninguna ruta de su tabla encaja con el destino | `ip route` del **origen**: falta una ruta o la ruta por defecto |
| `100% packet loss` | El paquete **salió** y no volvió nada | Sigue el camino con `tcpdump` en cada salto: ¿llega al router?, ¿sale por la otra interfaz?, ¿llega al destino?, ¿tiene el destino ruta de vuelta? |
| `From X … Time to live exceeded` | Un router descartó el paquete con TTL 0: suele ser un bucle de rutas | `traceroute -n`: si las IPs se repiten, hay bucle |
| `From X … Destination Host Unreachable` | El último equipo preguntó por ARP y nadie contestó: la IP no existe en esa red | ¿Está el destino encendido, en esa red y con esa IP? Tarda unos 3 s en aparecer: con `-W1`, ping se rinde antes y solo verás `100% packet loss` |

Las causas típicas de `100% packet loss` en el bloque 1, en orden: el router no reenvía (`sysctl net.ipv4.ip_forward` da `0`), al destino le falta la ruta de vuelta, o los prefijos de los dos extremos no encajan ([ejercicio 03, paso 8](../../exercises/03-capa2/README.md)).

## El archivo `.pcap` está vacío

```console
$ podman exec rl-pc2 tcpdump -nr /tmp/c.pcap
tcpdump: truncated dump file; tried to read 4 file header bytes, only got 0
```

Sin `-U`, `tcpdump -w` guarda los paquetes en un búfer y los escribe en bloques. Si lees el archivo mientras captura, puede estar a 0 bytes. Usa siempre `-U` al escribir en un archivo:

```console
$ podman exec -d rl-pc2 tcpdump -U -ni eth0 -c 4 -w /tmp/c.pcap icmp
```

Si el archivo existe pero no tiene los paquetes que esperabas, revisa la interfaz (`-i`) y el filtro: con `-i eth0` no ves lo que pasa por otra interfaz del mismo equipo. Prueba `-i any`.

## `pkill tcpdump` no para la captura

En Ubuntu, el perfil de AppArmor del `tcpdump` del sistema también se aplica al `tcpdump` de dentro del contenedor y no le deja recibir señales: `pkill tcpdump` (y `timeout`) no dan error, pero la captura sigue viva (`podman exec rl-pc2 ps` la sigue mostrando). Por eso las guías capturan con `-c N`, que para sola al llegar a N paquetes:

```console
$ podman exec -d rl-pc2 tcpdump -U -ni eth0 -c 4 -w /tmp/c.pcap icmp
```

Una captura que se queda colgada no molesta, salvo que vuelvas a capturar en el **mismo archivo**: las dos escriben a la vez y la lectura sale rota (`Invalid header` o `unknown file format`). Usa otro nombre de archivo, o recrea el equipo con `bash scripts/escenario.sh NN`.

## `tcpdump` no muestra nada aunque el ping funciona

Estás capturando en un equipo por el que ese tráfico **no pasa**. Un switch solo envía cada trama por el puerto del destino, así que `pc3` no ve lo que se dicen `pc1` y `pc2` ([ejercicio 03, paso 7](../../exercises/03-capa2/README.md)). Captura en el origen, en el destino o en un router del camino.

## Después de recrear el router, nada pasa por él

Si borras y vuelves a crear el router (como en el [ejercicio 07, paso 1](../../exercises/07-nat/README.md)), los equipos siguen enviando a la MAC del router **anterior**, que ya no existe:

```console
$ podman exec rl-pc1 ip neigh
10.10.1.254 dev eth0 lladdr 32:08:9c:b5:82:de REACHABLE
```

Se arregla solo cuando caduca la entrada, o al momento con un ARP gratuito desde el router, en cada red:

```console
$ podman exec rl-router arping -U -c1 -I lan 10.10.1.254
$ podman exec rl-router arping -U -c1 -I dmz 10.10.2.254
```

## Los ping pequeños pasan, pero lo grande se queda colgado

Un `ping` normal funciona y un `curl` o una copia se quedan a medias: es un problema de **MTU**. Algún enlace del camino admite paquetes más pequeños y el aviso ICMP *Frag needed* no llega (un firewall lo tira). Compruébalo con `tracepath -n IP` y con `ping -M do -s N IP` bajando `N` hasta que pase ([ejercicio 05](../../exercises/05-icmp-mtu/README.md)). Si creaste una regla en la tabla `filtro`, bórrala: `nft delete table ip filtro`.

## "Connection refused" o "timed out"

| Lo que ves | Qué significa |
|---|---|
| `Connection refused`, al instante | Llegaste al equipo, pero nada escucha en ese puerto (o un firewall contesta RST en su nombre) |
| `timed out`, tras esperar | El SYN no obtuvo respuesta: un firewall lo tira, o no hay camino |

Mira qué escucha con `ss -tlnp` en el servidor y las reglas con `nft list ruleset` en el router ([ejercicio 06, paso 7](../../exercises/06-tcp-udp/README.md)).

## `udhcpc` repite "broadcasting discover" sin parar

```console
$ podman exec rl-pc3 udhcpc -i eth0 -f -q
udhcpc: started, v1.37.0
udhcpc: broadcasting discover
udhcpc: broadcasting discover
udhcpc: broadcasting discover
udhcpc: broadcasting discover
udhcpc: broadcasting discover
udhcpc failed to get a DHCP lease
udhcpc: broadcasting discover
```

Nadie contesta. Sin `-n`, `udhcpc` lo intenta para siempre: córtalo con `Ctrl+C` y añade `-n` en adelante. Comprueba que el servidor está en marcha (`podman exec rl-router ss -ulnp` debe mostrar `0.0.0.0%lan:67`) y que el equipo está en `rl-lan`. Si acabas de reducir el pool (reto 3 del 08), puede estar lleno: el log del servidor dirá `no address available`.

## "dnsmasq: cannot open log /tmp/dnsmasq.log: Permission denied"

`dnsmasq` arranca como root, crea su log y luego sigue como el usuario `dnsmasq`. En `/tmp`, Linux no deja a root volver a abrir un archivo de otro usuario (`fs.protected_regular`), así que al **reiniciarlo** falla. Guarda el log en `/var/log`, como hacen las configuraciones del taller.

## Paré los dos `dnsmasq` del router

Desde el ejercicio 09, el router tiene dos: el de DHCP (`/etc/dhcp.conf`) y el resolvedor DNS (`/etc/resolvedor.conf`). `pkill dnsmasq` los para a la vez. Para uno solo, usa su archivo de PID: `kill $(cat /run/dnsmasq.pid)` (DHCP) o `kill $(cat /run/dnsmasq-dns.pid)` (DNS). Para volver a arrancarlos:

```console
$ podman exec rl-router dnsmasq --conf-file=/etc/dhcp.conf
$ podman exec rl-router dnsmasq --conf-file=/etc/resolvedor.conf
```

## "ping: NOMBRE: Try again"

```console
$ podman exec rl-pc1 ping -c1 -W1 srv.oficina.lab
ping: srv.oficina.lab: Try again
```

El equipo no tiene servidor DNS. Los equipos del taller se crean sin `/etc/resolv.conf` (`--dns none`): `cat: can't open '/etc/resolv.conf'` es normal hasta que se lo das a mano o por DHCP. Si ya lo tiene, prueba el servidor directamente con `dig @10.10.1.254 NOMBRE` ([ejercicio 09](../../exercises/09-dns/README.md)).

## Cambié un registro DNS y sigo viendo el antiguo

Es la caché del resolvedor: guarda cada respuesta durante su TTL. Pregunta al autoritativo con `dig @IP` para confirmar que el cambio está, y vacía la caché del router con `podman exec rl-router sh -c 'kill -HUP $(cat /run/dnsmasq-dns.pid)'` ([ejercicio 09, reto 4](../../exercises/09-dns/README.md)).

## "curl: (60) SSL certificate problem"

| Mensaje | Qué pasa |
|---|---|
| `self-signed certificate` | El certificado se firma a sí mismo y no le has dicho a `curl` que confíe en él: `--cacert` |
| `unable to get local issuer certificate` | Lo firma una CA que el cliente no conoce: dale el certificado de la CA, no el del servidor |
| `no alternative certificate subject name matches target …` | El nombre o la IP de la URL no están en el SAN del certificado |

Lee el certificado con `openssl x509 -in F.crt -noout -subject -issuer -dates -ext subjectAltName` ([ejercicio 10](../../exercises/10-http-tls/README.md)).

## "Address already assigned" o "RTNETLINK answers: File exists"

```console
$ podman exec rl-pc1 ip addr add 10.10.1.10/24 dev eth0
Error: ipv4: Address already assigned.
$ podman exec rl-pc1 ip route add default via 10.10.1.254
RTNETLINK answers: File exists
```

Esa IP o esa ruta ya está puesta: quizá repetiste un paso o `escenario.sh` ya la había creado. Compruébalo con `ip -br addr` o `ip route`. Para cambiar una ruta que ya existe, usa `ip route replace` en lugar de `add`.

## "sysctl: error setting key …: Read-only file system"

El equipo se creó sin `--security-opt unmask=/proc/sys`. Créalo siempre con `bash scripts/equipo.sh`, que pone todas las opciones del taller. Para arreglar uno ya creado, bórralo (`podman rm -f rl-NOMBRE`) y vuelve a crearlo con el script.

## "mount of /sys failed: Operation not permitted" con `ip netns exec`

`ip netns exec` entra en el namespace y además intenta montar un `/sys` nuevo, y un contenedor sin root no puede montar nada. Usa el script `ns` del ejercicio 12 (`ns a ip link`), que entra con `nsenter` sin montar nada. Ver [12, paso 2](../../exercises/12-red-a-mano/README.md).

## IPv6: llega el anuncio del router, pero el equipo no se pone dirección

Podman crea los equipos con la autoconfiguración de IPv6 apagada (`autoconf=0`), así que ven el anuncio y lo ignoran. Enciéndela en el equipo y espera al siguiente anuncio:

```console
$ podman exec rl-pc1 sysctl -w net.ipv6.conf.eth0.autoconf=1
```

Una dirección marcada `tentative` todavía está pasando la detección de duplicados (un segundo o dos). Si queda en `dadfailed`, otro equipo ya la tiene: quítala con `ip -6 addr del`. Ver [11, paso 4](../../exercises/11-ipv6/README.md).

## FRR no arranca, o `podman exec` se queda colgado al arrancarlo

- **El equipo no se creó con `--frr`.** FRR necesita la capacidad `SYS_ADMIN`, y solo se puede dar al crear el contenedor. Bórralo y créalo con `bash scripts/equipo.sh --frr …`.
- **La salida de `frrinit.sh` va a la terminal.** Los procesos de FRR se quedan con ella abierta y `podman exec` espera a que se cierre, para siempre. Arráncalo siempre mandando la salida a un archivo: `sh -c '/usr/lib/frr/frrinit.sh start > /var/log/frr.log 2>&1'`.

## Después de `frrinit.sh restart` (o `stop`), OSPF deja de funcionar

Dentro de un contenedor, `frrinit.sh` no puede parar todos sus procesos y deja FRR a medias: siguen `ospfd` y `staticd`, pero sin `zebra`, que es quien instala las rutas en el kernel. Arranca FRR **una vez** por router y cambia lo demás en vivo con `vtysh -c 'conf t' -c …`. Si ya lo rompiste, recrea las dos sedes con `bash scripts/escenario.sh 13`.

## OSPF tarda cada vez más en reaccionar

Tras varios cambios seguidos (costes, enlaces que caen y vuelven), FRR espacia los recálculos de rutas hasta 5 segundos para no saturarse. No es una avería: espera a que la ruta cambie (`ip route show PREFIJO` en bucle) en vez de suponer que ya cambió.

## Con `netem` hay pérdida, pero TCP casi no se entera

Las redes de Podman usan una MTU de 65520 bytes, y con ella cada paquete que se pierde lleva 43 veces más datos que en un cable de verdad: TCP envía tan pocos que la pérdida casi no le afecta. Pon los dos extremos en 1500 (`ip link set eth0 mtu 1500`) antes de medir. Ver [14, paso 1](../../exercises/14-diagnostico/README.md).

## La imagen no se construye

`podman build -t localhost/rl-net:1 rl-net/` necesita internet la **primera** vez (descarga Alpine y sus paquetes, ~190 MB). Si falla en `apk add`, comprueba la conexión o el proxy y repite: lo ya descargado queda en caché. Después, el taller funciona sin red.

## Quiero empezar de cero

```console
$ bash scripts/cleanup.sh -y
```

Borra todos los equipos (`rl-*`) y redes (`rl-*`) del taller. La imagen se conserva; con `--images` también la borra.
