# Cheat sheet

> Los comandos del taller en una página. Dentro de un equipo los escribes tal cual (`pc1:/# ip route`); desde tu terminal, delante va `podman exec rl-EQUIPO` (`podman exec rl-pc1 ip route`).

## El laboratorio

| Comando | Para qué |
|---|---|
| `bash scripts/doctor.sh` | ¿Está lista tu máquina? |
| `podman build -t localhost/rl-net:1 rl-net/` | Construir la imagen de los equipos (una vez) |
| `bash scripts/red.sh rl-NOMBRE` | Crear un switch |
| `bash scripts/equipo.sh NOMBRE rl-RED` | Crear un equipo con `eth0` en esa red |
| `bash scripts/equipo.sh NOMBRE rl-A:if1 rl-B:if2` | Crear un equipo con varias interfaces (un router) |
| `bash scripts/equipo.sh --frr NOMBRE …` | Un equipo que pueda correr FRR (OSPF) |
| `podman exec -it rl-NOMBRE sh` | Entrar en un equipo (`exit` para salir) |
| `podman exec rl-NOMBRE CMD` | Ejecutar un comando en un equipo sin entrar |
| `podman exec -d rl-NOMBRE CMD` | Igual, pero en segundo plano (para `tcpdump`) |
| `bash scripts/topologia.sh` | Equipos, interfaces, IPs, rutas y qué hay en cada red |
| `bash scripts/escenario.sh NN` (`03`…`11`, `13`) | Reconstruir la red como queda al final de ese ejercicio |
| `bash scripts/escenario.sh sede1` | La oficina central completa con OSPF: la base del reto 15 |
| `bash exercises/NN-*/check.sh [--pre]` | Verificar un ejercicio (o si puedes empezarlo) |
| `bash scripts/cleanup.sh [-y] [--images]` | Borrar todos los equipos y redes del taller (y la imagen) |

## Interfaces y direcciones: `ip`

| Comando | Para qué |
|---|---|
| `ip -br link` | Interfaces: nombre, estado y MAC |
| `ip -br addr` | Interfaces con sus IPs |
| `ip addr add 10.10.1.10/24 dev eth0` | Poner una IP (con su prefijo) |
| `ip addr del 10.10.1.10/24 dev eth0` | Quitarla |
| `ip link set eth0 up` · `down` | Encender o apagar una interfaz |
| `ip -s link show dev eth0` | Contadores de paquetes y errores |
| `ip addr help` · `ip route help` | Ayuda de cada subcomando |

`ip a`, `ip r`, `ip l` y `ip n` son abreviaturas de `ip addr`, `ip route`, `ip link` e `ip neigh`.

## Rutas

| Comando | Para qué |
|---|---|
| `ip route` | Tabla de rutas |
| `ip route get IP` | Por dónde saldría un paquete hacia esa IP |
| `ip route add default via GW` | Ruta por defecto |
| `ip route add RED/PREF via GW` | Ruta hacia una red concreta |
| `ip route del RED/PREF` | Quitar una ruta |
| `sysctl net.ipv4.ip_forward` · `sysctl -w net.ipv4.ip_forward=1` | Ver / activar el reenvío (convertir un Linux en router) |

## Vecinos (ARP)

| Comando | Para qué |
|---|---|
| `ip neigh` | Tabla de vecinos: IP → MAC |
| `ip neigh flush dev eth0` | Vaciarla (para volver a ver ARP) |
| `arping -I eth0 -c2 IP` | Preguntar por ARP quién tiene una IP |
| `arping -D -I eth0 -c2 IP` | ¿Está ocupada esa IP? (detección de duplicados) |
| `bridge fdb show br BRIDGE` | Tabla de MACs de un switch Linux |

## Probar y seguir paquetes

| Comando | Para qué |
|---|---|
| `ping -c3 IP` | ¿Llego y vuelvo? (`-W1` espera 1 s por respuesta) |
| `ping -t N IP` | Ping con un TTL concreto |
| `ping -b IP_BROADCAST` | Ping a un broadcast |
| `traceroute -n IP` | Los routers del camino (`-n`: sin nombres) |
| `ss -tln` · `ss -uln` | Puertos TCP / UDP en escucha (`-p`: qué programa) |
| `ss -tn` | Conexiones TCP establecidas |

## Capturar: `tcpdump`

| Comando | Para qué |
|---|---|
| `tcpdump -ni eth0` | Capturar y mostrar (`-n`: sin nombres) |
| `tcpdump -eni eth0 arp` | Con MACs (`-e`), solo ARP |
| `tcpdump -vni eth0 icmp` | Con las cabeceras completas (`-v`): TTL, id… |
| `tcpdump -ni any icmp` | En todas las interfaces, con `In`/`Out` |
| `tcpdump -U -ni eth0 -w /tmp/f.pcap FILTRO` | Guardar en un archivo (`-U`: sin búfer) |
| `tcpdump -c 2 …` | Parar después de 2 paquetes |
| `tcpdump -nr /tmp/f.pcap` | Leer un archivo de captura |
| `tshark -r /tmp/f.pcap -V` | Diseccionar capa a capa |
| `tshark -r /tmp/f.pcap -Y FILTRO` | Solo lo que cumpla un filtro de Wireshark (`tls`, `http.request`, `dhcp`) |
| `tshark -r /tmp/f.pcap -q -z follow,tcp,ascii,0` | Reconstruir una conexión TCP como texto |

Filtros BPF: `arp`, `icmp`, `host 10.10.1.20`, `net 10.10.1.0/24`, `port 53`, `tcp`, `udp`, combinados con `and`, `or`, `not` y comillas: `'arp or icmp'`.

Patrón para capturar mientras haces otra cosa (`-c 4`: dos pings son 4 paquetes, ida y vuelta; con `-c` la captura para sola, porque en Ubuntu `pkill tcpdump` no la para):

```console
$ podman exec -d rl-pc2 tcpdump -U -ni eth0 -c 4 -w /tmp/c.pcap icmp
$ podman exec rl-pc1 ping -c2 10.10.1.20
$ podman exec rl-pc2 tcpdump -nr /tmp/c.pcap
```

## MTU e ICMP (05)

| Comando | Para qué |
|---|---|
| `ip link set IFAZ mtu N` | Cambiar la MTU de una interfaz |
| `ping -M do -s N IP` | Ping de N bytes de datos (+ 28 de cabeceras) sin permitir fragmentar |
| `tracepath -n IP` | Saltos y MTU del camino (`pmtu`) |
| `mtr -n -r -c N IP` | Pérdidas y tiempos por salto |
| `ip route get IP` · `ip route flush cache` | Ver la MTU aprendida (`cache … mtu`) / olvidarla |

## Puertos y conexiones (06)

| Comando | Para qué |
|---|---|
| `ss -tulnp` | Puertos TCP y UDP en escucha, con su programa |
| `ss -tan` | Todas las conexiones TCP y su estado (`ESTAB`, `TIME-WAIT`…) |
| `nc -zv IP PUERTO[-PUERTO]` | ¿Está abierto? |
| `echo hola \| nc -u -w1 IP PUERTO` | Enviar un datagrama UDP |
| `httpd -p PUERTO -h DIR` | Servidor web mínimo (busybox) |
| `socat udp-listen:P,fork exec:cat` | Servicio de eco UDP |

Un puerto **cerrado** contesta RST ("Connection refused") al instante; uno **filtrado** no contesta ("timed out").

## Firewall y NAT: `nft` (05–07)

| Comando | Para qué |
|---|---|
| `nft list ruleset` | Todo el firewall |
| `nft add table ip T` · `nft delete table ip T` | Crear / borrar una tabla (con todo lo que tenga) |
| `nft add chain ip T C '{ type filter hook forward priority 0; }'` | Cadena de filtrado (`input`, `forward`, `output`) |
| `nft add chain ip nat postrouting '{ type nat hook postrouting priority srcnat; }'` | Cadena de NAT de origen |
| `nft add rule ip nat postrouting oifname wan masquerade` | Salir a internet con la IP de la `wan` |
| `nft add chain ip nat prerouting '{ type nat hook prerouting priority dstnat; }'` | Cadena de NAT de destino |
| `nft add rule ip nat prerouting iifname wan tcp dport 80 dnat to IP` | Publicar un servicio interno |
| `nft -a list chain ip T C` · `nft delete rule ip T C handle N` | Ver los números de regla / borrar una |
| `conntrack -L` | Conexiones que sigue el kernel, con sus traducciones |
| `arping -U -c1 -I IFAZ IP` | ARP gratuito: "esta IP está ahora en esta MAC" |

## DHCP (08)

| Comando | Para qué |
|---|---|
| `dnsmasq --conf-file=F` | Arrancar dnsmasq (DHCP y/o DNS) con una configuración |
| `kill $(cat /run/dnsmasq.pid)` | Parar un dnsmasq concreto (`pkill dnsmasq` para todos) |
| `udhcpc -i eth0 -f -q -n` | Pedir IP por DHCP y terminar |
| `ip addr flush dev eth0` | Quitar todas las IPs de una interfaz |
| `cat /var/lib/misc/dnsmasq.leases` | Préstamos del servidor |

Claves de `dhcp.conf`: `dhcp-range=` (el pool), `dhcp-option=option:router,…` y `option:dns-server,…`, `dhcp-host=MAC,IP` (reserva), `domain=` (línea `search`).

## DNS (09)

| Comando | Para qué |
|---|---|
| `dig @SERVIDOR NOMBRE [TIPO]` | Preguntar a un servidor concreto (A, AAAA, MX, TXT, CNAME…) |
| `dig +short …` · `dig +noall +answer …` | Solo la respuesta |
| `dig -x IP` | Búsqueda inversa (PTR) |
| `getent hosts NOMBRE` | Resolver como lo hacen los programas |
| `echo nameserver IP > /etc/resolv.conf` | Decirle a un Linux qué DNS usar |
| `kill -HUP $(cat PIDFILE)` | Vaciar la caché de un dnsmasq |

Claves de dnsmasq: `local=/ZONA/` y `host-record=`, `cname=`, `mx-host=`, `txt-record=` (autoritativo); `server=/ZONA/IP` y `server=IP` (resolvedor); `log-queries`.

## HTTP y TLS (10)

| Comando | Para qué |
|---|---|
| `curl -sv URL` | La conversación completa (DNS, TCP, TLS y HTTP) |
| `curl -si URL` · `curl -sI URL` | Con las cabeceras de la respuesta / solo cabeceras |
| `curl -d 'a=1&b=2' URL` | Enviar un formulario (`POST`) |
| `curl --cacert F.crt URL` · `curl -k URL` | Verificar con ese certificado o CA / no verificar (solo para diagnosticar) |
| `curl --resolve NOMBRE:443:IP URL` | Conectar a una IP haciendo como que el nombre resolvió a ella |
| `printf "GET / HTTP/1.1\r\nHost: H\r\nConnection: close\r\n\r\n" \| nc H 80` | HTTP a mano |
| `openssl req -x509 -newkey rsa:2048 -nodes -days N -subj /CN=… -addext subjectAltName=DNS:… -keyout K -out C` | Certificado autofirmado |
| `openssl x509 -in C -noout -subject -issuer -dates -ext subjectAltName` | Leer un certificado |
| `openssl s_client -connect H:443 -brief </dev/null` | Probar TLS y ver qué certificado presenta |
| `socat openssl-listen:443,reuseaddr,fork,cert=C,key=K,verify=0 tcp:127.0.0.1:80` | Poner TLS delante de un servicio |

## IPv6 (11)

| Comando | Para qué |
|---|---|
| `ip -6 addr` · `ip -6 route` · `ip -6 neigh` | Direcciones, rutas y vecinos IPv6 |
| `ping ff02::1%eth0` | Ping a todos los equipos del enlace (la `%` dice por qué interfaz) |
| `sysctl -w net.ipv6.conf.all.forwarding=1` | Que un router reenvíe IPv6 |
| `sysctl -w net.ipv6.conf.eth0.autoconf=1` | Que un equipo construya su dirección con los prefijos anunciados (SLAAC) |
| `dnsmasq --conf-file=ra.conf` (`enable-ra`, `ra-only`) | Enviar anuncios de router |
| `tcpdump … 'icmp6 and ip6[40] == 134'` | Capturar solo los anuncios de router |
| `curl 'http://[2001:db8::10]/'` | Una dirección IPv6 en una URL, entre corchetes |

## La red a mano: namespaces, bridges y VLANs (12)

| Comando | Para qué |
|---|---|
| `ip netns add X` · `ip netns list` · `ip netns del X` | Crear, listar y borrar namespaces de red |
| `ip netns exec X CMD` | Ejecutar un comando en un namespace (en la caja, `ns X CMD`) |
| `ip link add A type veth peer name B [netns X]` | Un cable: dos interfaces unidas |
| `ip link add br0 type bridge` · `ip link set IF master br0` | Un switch, y enchufarle un puerto |
| `bridge link` · `bridge fdb show` | Puertos del switch y su tabla de MAC |
| `ip link set br0 type bridge vlan_filtering 1` | Activar las VLAN en el switch |
| `bridge vlan add dev IF vid N [pvid untagged]` | Puerto trunk (etiquetado) o de acceso (`pvid untagged`) |
| `ip link add link eth0 name eth0.N type vlan id N` | Subinterfaz 802.1Q en un equipo |
| `tcpdump -e` | Ver la cabecera Ethernet, con las etiquetas de VLAN |

## OSPF con FRR (13)

| Comando | Para qué |
|---|---|
| `sed -i 's/^ospfd=no/ospfd=yes/' /etc/frr/daemons` | Activar `ospfd` |
| `/usr/lib/frr/frrinit.sh start > /var/log/frr.log 2>&1` | Arrancar FRR (una vez por router) |
| `vtysh -c 'show ip ospf neighbor'` | Vecinos OSPF y su estado (`Full`) |
| `vtysh -c 'show ip ospf route'` | Las rutas que calculó OSPF, con su coste |
| `vtysh -c 'show ip ospf interface IF'` | Coste, temporizadores y tipo de red de una interfaz |
| `vtysh -c 'conf t' -c 'interface IF' -c 'ip ospf cost N'` | Cambiar la configuración en vivo |
| `ip route` (`proto ospf`) | Las rutas que FRR instaló en el kernel |

Claves de `frr.conf`: `router ospf` con `ospf router-id` y `network PREFIJO area 0`; en cada `interface`, `ip ospf cost`, `ip ospf hello-interval`/`dead-interval`, `ip ospf network point-to-point` e `ip ospf passive`.

## Rendimiento y diagnóstico (14)

| Comando | Para qué |
|---|---|
| `iperf3 -s -D` · `iperf3 -c IP -t 5` | Servidor y cliente: medir el caudal TCP |
| `iperf3 -c IP -R` | Medir en sentido contrario (el servidor envía) |
| `iperf3 -c IP -u -b 20M` | Medir con UDP a un ritmo fijo: pérdida y *jitter* |
| `ping -c50 -i0.2 -q IP` | Latencia y pérdida, solo el resumen |
| `tc qdisc add dev IF root netem delay 20ms rate 50mbit loss 2%` | Imitar una WAN: retardo, límite y pérdida |
| `tc qdisc change …` · `tc qdisc del dev IF root` | Cambiar o quitar `netem` |
| `tc -s qdisc show dev IF` | Las cuentas de la cola: enviados y descartados |
| `ip -br link` → `ip -br addr` → `ip route` → `nc -zv IP PUERTO` | Capa por capa, de abajo arriba |

## Subredes: `ipcalc`

| Comando | Para qué |
|---|---|
| `ipcalc -nbm IP/PREF` | Red, broadcast y máscara (el de busybox, dentro de los equipos) |

| Prefijo | Máscara | Direcciones | Equipos |
|---|---|---|---|
| `/24` | `255.255.255.0` | 256 | 254 |
| `/25` | `255.255.255.128` | 128 | 126 |
| `/26` | `255.255.255.192` | 64 | 62 |
| `/27` | `255.255.255.224` | 32 | 30 |
| `/28` | `255.255.255.240` | 16 | 14 |
| `/30` | `255.255.255.252` | 4 | 2 |
| `/16` | `255.255.0.0` | 65 536 | 65 534 |

## Tu máquina (ejercicio 01)

| Comando | Para qué |
|---|---|
| `ip -br addr` · `ip route` · `ip neigh` | Lo mismo que en los equipos |
| `ss -tlnp` | Qué escucha, y quién |
| `resolvectl dns` · `cat /etc/resolv.conf` | Qué DNS usas |
| `getent hosts NOMBRE` | Resolver un nombre como lo hacen los programas |
