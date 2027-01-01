# 03 · Capa 2: dos equipos en un switch

> **Objetivo:** conectar dos equipos en el mismo switch y que se hablen. Por el camino verás cómo un equipo averigua la MAC de otro (ARP), capturarás esa conversación con `tcpdump`, comprobarás qué hace un switch con cada trama y provocarás el error clásico de dos prefijos que no encajan.

![Capa 2: pc1 pregunta por broadcast quién tiene 10.10.1.20; pc2 contesta con su MAC directamente a pc1](../../docs/assets/diagrams/arp.svg)

## Antes de empezar

```console
$ bash exercises/03-capa2/check.sh --pre
```

Comprueba que existe la imagen de los equipos y que no quedan la red `rl-lan` ni los equipos `pc1`, `pc2` y `pc3` de antes. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Un switch y dos equipos

```console
$ bash scripts/red.sh rl-lan
+ podman network create --internal --disable-dns --ipam-driver none --label lab.workshop=redes-linux rl-lan
✔ red rl-lan lista
$ bash scripts/equipo.sh pc1 rl-lan
+ podman run -d --name rl-pc1 --hostname pc1 --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-lan:interface_name=eth0 localhost/rl-net:1
✔ equipo pc1 listo. Entra con:  podman exec -it rl-pc1 sh
$ bash scripts/equipo.sh pc2 rl-lan
+ podman run -d --name rl-pc2 --hostname pc2 --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-lan:interface_name=eth0 localhost/rl-net:1
✔ equipo pc2 listo. Entra con:  podman exec -it rl-pc2 sh
```

### Paso 2 — Sin IP no hay conversación

Están en el mismo switch, pero ninguno tiene IPv4:

```console
$ podman exec rl-pc1 ping -c1 10.10.1.20
ping: connect: Network unreachable
```

*Network unreachable* lo dice `pc1` sin enviar nada: no tiene ninguna ruta que lleve a `10.10.1.20`.

### Paso 3 — Ponles dirección

Dentro de `pc1`:

```console
$ podman exec -it rl-pc1 sh
pc1:/# ip addr add 10.10.1.10/24 dev eth0
pc1:/# ip -br addr show eth0
eth0@if4         UP             10.10.1.10/24 fe80::247a:17ff:fedc:2df0/64
pc1:/# ip route
10.10.1.0/24 dev eth0 proto kernel scope link src 10.10.1.10
pc1:/# exit
```

Y en `pc2`, sin entrar:

```console
$ podman exec rl-pc2 ip addr add 10.10.1.20/24 dev eth0
```

Los dos están en `10.10.1.0/24` (lo calculaste en el 02): para cada uno, el otro es **local**.

> ⚠️ **Cuidado:** esta configuración vive en la memoria del equipo. Si lo apagas (`podman stop`) o reinicias tu máquina, al encenderlo vuelve sin IP. Es igual en un Linux real: lo que haces con `ip` no se guarda. Para que sobreviva hay que escribirlo en la configuración del sistema (netplan, NetworkManager, systemd-networkd). Si te pasa, [`escenario.sh`](../../scripts/escenario.sh) lo reconstruye: `bash scripts/escenario.sh 03`.

### Paso 4 — Se hablan

```console
$ podman exec rl-pc1 ping -c3 10.10.1.20
PING 10.10.1.20 (10.10.1.20) 56(84) bytes of data.
64 bytes from 10.10.1.20: icmp_seq=1 ttl=64 time=0.087 ms
64 bytes from 10.10.1.20: icmp_seq=2 ttl=64 time=0.051 ms
64 bytes from 10.10.1.20: icmp_seq=3 ttl=64 time=0.032 ms

--- 10.10.1.20 ping statistics ---
3 packets transmitted, 3 received, 0% packet loss, time 2065ms
rtt min/avg/max/mdev = 0.087/0.056/0.087/0.022 ms
```

`ping` envía un *echo request* de ICMP y espera el *echo reply*. Fíjate en `ttl=64`: recuérdalo para el ejercicio 04.

### Paso 5 — La tabla de vecinos

Para entregar el ping, `pc1` necesitó la **MAC** de `pc2`. Ahora la tiene apuntada:

```console
$ podman exec rl-pc1 ip neigh
10.10.1.20 dev eth0 lladdr 0e:c0:13:58:68:38 REACHABLE
$ podman exec rl-pc2 ip -br link show eth0
eth0@if5         UP             0e:c0:13:58:68:38 <BROADCAST,MULTICAST,UP,LOWER_UP>
```

Coinciden. Las IPs son para encontrar al equipo; las MACs, para entregarle la trama en el cable.

### Paso 6 — Captura la conversación ARP

Borra la tabla de `pc1`, pon a `pc2` a escuchar y repite el ping:

```console
$ podman exec rl-pc1 ip neigh flush all
$ podman exec -d rl-pc2 tcpdump -U -eni eth0 -c 2 -w /tmp/arp.pcap arp
$ podman exec rl-pc1 ping -c1 10.10.1.20
PING 10.10.1.20 (10.10.1.20) 56(84) bytes of data.
64 bytes from 10.10.1.20: icmp_seq=1 ttl=64 time=0.104 ms

--- 10.10.1.20 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.104/0.104/0.104/0.000 ms
$ podman exec rl-pc2 tcpdump -enr /tmp/arp.pcap
reading from file /tmp/arp.pcap, link-type EN10MB (Ethernet), snapshot length 262144
22:25:44.433938 26:7a:17:dc:2d:f0 > ff:ff:ff:ff:ff:ff, ethertype ARP (0x0806), length 42: Request who-has 10.10.1.20 tell 10.10.1.10, length 28
22:25:44.433944 0e:c0:13:58:68:38 > 26:7a:17:dc:2d:f0, ethertype ARP (0x0806), length 42: Reply 10.10.1.20 is-at 0e:c0:13:58:68:38, length 28
```

```anatomia
tcpdump -U -eni eth0 -c 2 -w /tmp/arp.pcap arp
-U                           → escribe cada paquete en cuanto llega (si no, se queda en un búfer)
-eni eth0                    → tres opciones juntas: -e muestra también las MACs (la cabecera Ethernet, capa 2), -n no traduce IPs a nombres ni puertos a servicios, e -i eth0 es la interfaz en la que escucha
-c 2                         → para después de 2 paquetes
-w /tmp/arp.pcap             → los guarda en un archivo pcap en lugar de mostrarlos
arp                          → el filtro: solo ARP (la sintaxis de filtros se llama BPF)
```

Las dos tramas, una por línea:

1. `pc1` (`26:7a:…`) manda a **`ff:ff:ff:ff:ff:ff`**, el broadcast de capa 2, que le llega a todo el switch: "¿quién tiene `10.10.1.20`? Díselo a `10.10.1.10`".
2. `pc2` contesta **solo a `pc1`** (a su MAC): "`10.10.1.20` está en `0e:c0:…`".

Después ya va el ping, de MAC a MAC. Un archivo `.pcap` se puede abrir con Wireshark, `tshark` o `tcpdump -r`.

> 🐚 **Shell · `podman exec -d`:** `-d` deja el comando corriendo en segundo plano dentro del equipo (como `&` en tu shell). Por eso `tcpdump` se queda escuchando mientras haces el ping.

### Paso 7 — Qué hace el switch con cada trama

Enchufa un tercer equipo, ponlo a escuchar **todo** lo que le llegue y repite la conversación entre `pc1` y `pc2`:

```console
$ bash scripts/equipo.sh pc3 rl-lan
+ podman run -d --name rl-pc3 --hostname pc3 --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-lan:interface_name=eth0 localhost/rl-net:1
✔ equipo pc3 listo. Entra con:  podman exec -it rl-pc3 sh
$ podman exec -d rl-pc3 tcpdump -U -eni eth0 -c 1 -w /tmp/pc3.pcap 'arp or icmp'
$ podman exec rl-pc1 ip neigh flush all
$ podman exec rl-pc1 ping -c3 10.10.1.20
PING 10.10.1.20 (10.10.1.20) 56(84) bytes of data.
64 bytes from 10.10.1.20: icmp_seq=1 ttl=64 time=0.098 ms
64 bytes from 10.10.1.20: icmp_seq=2 ttl=64 time=0.049 ms
64 bytes from 10.10.1.20: icmp_seq=3 ttl=64 time=0.051 ms

--- 10.10.1.20 ping statistics ---
3 packets transmitted, 3 received, 0% packet loss, time 2041ms
rtt min/avg/max/mdev = 0.049/0.066/0.098/0.022 ms
$ podman exec rl-pc3 tcpdump -enr /tmp/pc3.pcap
reading from file /tmp/pc3.pcap, link-type EN10MB (Ethernet), snapshot length 262144
22:25:47.074642 26:7a:17:dc:2d:f0 > ff:ff:ff:ff:ff:ff, ethertype ARP (0x0806), length 42: Request who-has 10.10.1.20 tell 10.10.1.10, length 28
```

`pc3` solo oyó la **pregunta** (broadcast). Ni la respuesta ni los seis paquetes del ping: iban de una MAC a otra, y el switch solo los envió por el puerto donde estaba el destino. Un switch **aprende** en qué puerto está cada MAC mirando el origen de las tramas que pasan, y lo apunta en su tabla. Si tienes `bridge` en tu máquina (paquete `iproute2`), puedes ver esa tabla desde fuera:

```console
$ podman unshare --rootless-netns bridge fdb show br "$(podman network inspect rl-lan --format '{{.NetworkInterface}}')" | grep -v permanent
26:7a:17:dc:2d:f0 dev veth0 master podman2
0e:c0:13:58:68:38 dev veth1 master podman2
8a:27:b8:28:79:2a dev veth2 master podman2
```

`podman network inspect … --format '{{.NetworkInterface}}'` da el nombre del bridge de `rl-lan` en tu máquina (aquí, `podman2`), y `$( … )` lo mete en el comando. Cada MAC aparece con el puerto (`veth`) por el que se la vio.

> 💡 **Tip:** por eso, en una red con switches, conectar un equipo y "escuchar" no basta para ver el tráfico de otros. Los atacantes lo saben y usan ARP spoofing para que el tráfico pase por ellos; las defensas lo saben y usan puertos espejo (SPAN) para que el IDS lo vea todo. Los dos temas están en el taller de Seguridad de redes.

Ya no necesitas a `pc3`:

```console
$ podman rm -f rl-pc3
rl-pc3
```

### Paso 8 — Dos prefijos que no encajan

Cambia el prefijo de `pc2` a `/30` (por error, como pasa en la vida real):

```console
$ podman exec rl-pc2 ip addr del 10.10.1.20/24 dev eth0
$ podman exec rl-pc2 ip addr add 10.10.1.20/30 dev eth0
$ podman exec rl-pc2 ping -c1 -W1 10.10.1.10
ping: connect: Network unreachable
$ podman exec rl-pc1 ping -c1 -W2 10.10.1.20
PING 10.10.1.20 (10.10.1.20) 56(84) bytes of data.

--- 10.10.1.20 ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms
```

Para `pc2`, su red es ahora `10.10.1.20/30` (de `.20` a `.23`): `pc1` está "fuera", y sin ruta por defecto no sabe contestarle. El ping de `pc1` **llega** a `pc2`, pero la respuesta nunca sale. Es un fallo asimétrico típico: "yo le veo, él no me ve". Arréglalo:

```console
$ podman exec rl-pc2 ip addr del 10.10.1.20/30 dev eth0
$ podman exec rl-pc2 ip addr add 10.10.1.20/24 dev eth0
$ podman exec rl-pc1 ping -c1 -W2 10.10.1.20
PING 10.10.1.20 (10.10.1.20) 56(84) bytes of data.
64 bytes from 10.10.1.20: icmp_seq=1 ttl=64 time=0.067 ms

--- 10.10.1.20 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.067/0.067/0.067/0.000 ms
```

## Verifica

Deja `pc1` (`10.10.1.10/24`) y `pc2` (`10.10.1.20/24`) en `rl-lan`, y la captura del paso 6 en `pc2`:

```console
$ bash exercises/03-capa2/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Haz ping al **broadcast** de la red (`10.10.1.255`) desde `pc1`. ¿Contesta alguien? Busca la opción que hace falta.
2. ⭐⭐ Dale a `pc2` una **segunda** dirección, `10.10.1.21/24`, y comprueba que `pc1` llega a las dos. ¿Cambia la MAC en la tabla de vecinos de `pc1`?
3. ⭐⭐ Abre la captura del paso 6 con `tshark` y muestra **todos los campos** del paquete ARP.
4. ⭐⭐⭐ Pon a `pc1` y `pc2` la **misma** IP (`10.10.1.20`, en otro equipo nuevo). ¿Qué pasa? Busca cómo detectar una IP duplicada con `arping`.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `ping` se niega a hacer ping a un broadcast si no se lo pides explícitamente (`ping --help`).
- **2.** `ip addr add` admite varias direcciones por interfaz.
- **3.** `tshark -r ARCHIVO` y la opción de "detalle" (`-V`).
- **4.** `arping` está en la imagen (paquete `iputils`): su opción `-D` es *duplicate address detection*.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `podman exec rl-pc1 ping -b -c2 10.10.1.255`. Linux, por defecto, **no** contesta a pings al broadcast (`net.ipv4.icmp_echo_ignore_broadcasts = 1`): es una protección contra un ataque antiguo (*smurf*).
- **2.** `podman exec rl-pc2 ip addr add 10.10.1.21/24 dev eth0` y `ping` a las dos. La MAC es la misma: dos IPs, una sola tarjeta.
- **3.** `podman exec rl-pc2 tshark -r /tmp/arp.pcap -V`.
- **4.** `podman exec rl-pcX arping -D -I eth0 -c2 10.10.1.20`: si alguien contesta, la dirección ya está en uso.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza (después del ejercicio 04)

El ejercicio 04 sigue con esta misma red: no borres nada todavía. Cuando termines el 04:

```console
$ bash scripts/cleanup.sh -y
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `ip addr add 10.10.1.10/24 dev eth0` | Dar una IP a una interfaz |
| `ping -c N IP` | ¿Llega? (ICMP echo) |
| `ip neigh` / `ip neigh flush all` | Ver / borrar la tabla de vecinos (ARP) |
| `tcpdump -eni IFAZ FILTRO` | Capturar tramas, con MACs y sin traducir nombres |
| `tcpdump -U -w F.pcap …` / `tcpdump -r F.pcap` | Guardar una captura / leerla |
| `bridge fdb show` | La tabla de MACs de un switch Linux |
