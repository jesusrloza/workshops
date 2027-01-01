# 05 · ICMP y MTU: los mensajes de la red y el tamaño de los paquetes

> **Objetivo:** leer los mensajes con los que la red avisa de un problema (ICMP), medir un camino con `mtr` y `tracepath`, y entender la MTU: el tamaño máximo de paquete de cada enlace. Verás cómo un equipo descubre la MTU del camino con ayuda de ICMP, y por qué bloquear todo el ICMP "por seguridad" rompe la red de formas difíciles de diagnosticar.

![MTU: la LAN admite paquetes de 1500 bytes y la DMZ solo de 1400; el router avisa a pc1 con un ICMP "Frag needed" y pc1 ajusta el tamaño](../../docs/assets/diagrams/mtu.svg)

Empieza el bloque 2. Partes de la oficina tal como quedó al final del 04: `pc1` y `pc2` en la LAN, `srv` en la DMZ y el router entre las dos. A partir de aquí, cada ejercicio añade algo a esta misma red.

## Antes de empezar

Reconstruye la oficina del 04 (borra antes los equipos y redes del taller):

```console
$ bash scripts/escenario.sh 04
✔ escenario del ejercicio 04 listo
EQUIPO     INTERFAZ   ESTADO IPv4
pc1        eth0       UP     10.10.1.10/24
           ↳ ruta por defecto → 10.10.1.254
pc2        eth0       UP     10.10.1.20/24
router     lan        UP     10.10.1.254/24
           dmz        UP     10.10.2.254/24
           ↳ reenvía (ip_forward=1)
srv        eth0       UP     10.10.2.10/24
           ↳ ruta por defecto → 10.10.2.254

RED        EQUIPOS
rl-dmz     router srv
rl-lan     pc1 pc2 router
$ bash exercises/05-icmp-mtu/check.sh --pre
```

## Pasos

### Paso 1 — ICMP: el ping por dentro

`ping` usa **ICMP**, el protocolo de los mensajes de control de IP. Captura en el router, en todas sus interfaces, mientras haces un ping a `srv`:

```console
$ podman exec -d rl-router tcpdump -U -ni any -c 8 -w /tmp/icmp.pcap icmp
$ podman exec rl-pc1 ping -c1 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.
64 bytes from 10.10.2.10: icmp_seq=1 ttl=63 time=0.137 ms

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.137/0.137/0.137/0.000 ms
```

Deja la captura en marcha: en el paso 2 provocarás otros mensajes ICMP.

Fíjate en los números de la primera línea: `56(84)`. Son 56 bytes de datos, más 8 de cabecera ICMP, más 20 de cabecera IP: 84 bytes en total.

### Paso 2 — Cuando algo falla, la red te lo dice

Haz ping a una red que el router no conoce y a un equipo que no existe en la DMZ:

```console
$ podman exec rl-pc1 ping -c1 -W1 10.99.0.1
PING 10.99.0.1 (10.99.0.1) 56(84) bytes of data.
From 10.10.1.254 icmp_seq=1 Destination Net Unreachable

--- 10.99.0.1 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms
$ podman exec rl-pc1 ping -c1 10.10.2.99
PING 10.10.2.99 (10.10.2.99) 56(84) bytes of data.
From 10.10.1.254 icmp_seq=1 Destination Host Unreachable

--- 10.10.2.99 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms
$ podman exec rl-router tcpdump -nr /tmp/icmp.pcap
reading from file /tmp/icmp.pcap, link-type LINUX_SLL2 (Linux cooked v2), snapshot length 262144
Warning: interface names might be incorrect
00:34:27.731057 lan   In  IP 10.10.1.10 > 10.10.2.10: ICMP echo request, id 55416, seq 1, length 64
00:34:27.731086 dmz   Out IP 10.10.1.10 > 10.10.2.10: ICMP echo request, id 55416, seq 1, length 64
00:34:27.731104 dmz   In  IP 10.10.2.10 > 10.10.1.10: ICMP echo reply, id 55416, seq 1, length 64
00:34:27.731107 lan   Out IP 10.10.2.10 > 10.10.1.10: ICMP echo reply, id 55416, seq 1, length 64
00:34:27.882080 lan   In  IP 10.10.1.10 > 10.99.0.1: ICMP echo request, id 55417, seq 1, length 64
00:34:27.882107 lan   Out IP 10.10.1.254 > 10.10.1.10: ICMP net 10.99.0.1 unreachable, length 92
00:34:28.008258 lan   In  IP 10.10.1.10 > 10.10.2.99: ICMP echo request, id 55418, seq 1, length 64
00:34:31.115982 lan   Out IP 10.10.1.254 > 10.10.1.10: ICMP host 10.10.2.99 unreachable, length 92
```

Tres conversaciones distintas:

- **Echo request / echo reply:** el ping normal, que entra por `lan`, sale por `dmz` y vuelve.
- ***Net unreachable*:** el router no tiene ruta hacia `10.99.0.0`. Lo dice **él**, con su IP (`10.10.1.254`), y al instante.
- ***Host unreachable*:** el router sí conoce la red `10.10.2.0/24`, pero nadie contestó a su pregunta ARP por `10.10.2.99`. Fíjate en la hora: tardó **3 segundos**, lo que el router espera antes de rendirse.

Compáralo con el error del ejercicio 04, cuando `pc2` no tenía ruta:

```console
$ podman exec rl-pc2 ping -c1 -W1 10.99.0.1
ping: connect: Network unreachable
```

Este no es un mensaje ICMP: lo dice el propio `pc2` sin enviar nada. **Quién** dice "unreachable" te indica **dónde** está el problema: en tu equipo (`connect: Network unreachable`) o en un router del camino (`From 10.10.1.254 …`).

### Paso 3 — `mtr` y `tracepath`: el camino de un vistazo

`traceroute` hace una pasada. `mtr` la repite muchas veces y saca estadísticas de cada salto: es la herramienta para buscar en qué salto se pierden paquetes.

```console
$ podman exec rl-pc1 mtr -n -r -c3 10.10.2.10
Start: 2026-12-08T00:33:46+0000
HOST: pc1                         Loss%   Snt   Last   Avg  Best  Wrst StDev
  1.|-- 10.10.1.254                0.0%     3    0.1   0.1   0.1   0.1   0.0
  2.|-- 10.10.2.10                 0.0%     3    0.1   0.1   0.1   0.1   0.0
```

```anatomia
mtr -n -r -c3 10.10.2.10
-n                           → sin traducir IPs a nombres
-r                           → modo informe: hace las pasadas y escribe una tabla (sin -r, es una pantalla que se actualiza en vivo)
-c3                          → tres pasadas
10.10.2.10                   → el destino
```

`Loss%` es el porcentaje de paquetes perdidos en cada salto, y `Avg`, `Best` y `Wrst`, los tiempos en milisegundos. Una pérdida en un salto intermedio que **no** sigue en los siguientes no es un problema: muchos routers responden a `mtr` con baja prioridad.

`tracepath` hace lo mismo que `traceroute` y, además, mide otra cosa: la `pmtu`.

```console
$ podman exec rl-pc1 tracepath -n 10.10.2.10
 1?: [LOCALHOST]                      pmtu 65520
 1:  10.10.1.254                                           0.122ms
 1:  10.10.1.254                                           0.040ms
 2:  10.10.2.10                                            0.057ms reached
     Resume: pmtu 65520 hops 2 back 2
```

### Paso 4 — La MTU de cada enlace

La **MTU** (*Maximum Transmission Unit*) es el tamaño máximo de un paquete IP que cabe en un enlace. Cada interfaz tiene la suya:

```console
$ podman exec rl-pc1 ip link show eth0
2: eth0@if4: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 65520 qdisc noqueue state UP mode DEFAULT group default qlen 1000
    link/ether 82:75:9d:1b:d4:f4 brd ff:ff:ff:ff:ff:ff link-netnsid 0
```

En Ethernet, lo normal es **1500**. Los cables virtuales del laboratorio vienen con 65520 porque ningún hardware los limita. Pon la LAN como una Ethernet real y la DMZ a **1400**, como si estuviera detrás de un túnel o una VPN, que restan espacio a cada paquete:

```console
$ podman exec rl-pc1 ip link set eth0 mtu 1500
$ podman exec rl-pc2 ip link set eth0 mtu 1500
$ podman exec rl-router ip link set lan mtu 1500
$ podman exec rl-router ip link set dmz mtu 1400
$ podman exec rl-srv ip link set eth0 mtu 1400
$ podman exec rl-router ip link show dmz
2: dmz@if8: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1400 qdisc noqueue state UP mode DEFAULT group default qlen 1000
    link/ether da:ec:e1:41:64:c0 brd ff:ff:ff:ff:ff:ff link-netnsid 0
```

Los dos extremos de un enlace deben tener la **misma** MTU: por eso la cambias en el router **y** en `srv`.

Prueba el límite de la LAN con un ping al router. Con `-s` eliges los bytes de datos y con `-M do` prohíbes fragmentar el paquete (lo explica el paso siguiente). 1472 + 8 + 20 = 1500:

```console
$ podman exec rl-pc1 ping -c1 -M do -s 1472 10.10.1.254
PING 10.10.1.254 (10.10.1.254) 1472(1500) bytes of data.
1480 bytes from 10.10.1.254: icmp_seq=1 ttl=64 time=0.052 ms

--- 10.10.1.254 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.052/0.052/0.052/0.000 ms
$ podman exec rl-pc1 ping -c1 -M do -s 1473 10.10.1.254
PING 10.10.1.254 (10.10.1.254) 1473(1501) bytes of data.
ping: sendmsg: Message too large

--- 10.10.1.254 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms
```

Con un byte más, el paquete ya no cabe en `eth0`, y `pc1` se niega a enviarlo.

### Paso 5 — El camino tiene un enlace más estrecho

Ahora el mismo paquete de 1500, pero hacia `srv`. Sale bien de `pc1`, pero no cabe en la DMZ:

```console
$ podman exec rl-pc1 ping -c1 -M do -s 1472 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 1472(1500) bytes of data.
From 10.10.1.254 icmp_seq=1 Frag needed and DF set (mtu = 1400)

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms
```

El paquete lleva la marca **DF** (*Don't Fragment*: no fragmentar; es lo que pone `-M do`). El router no puede partirlo ni enviarlo entero, así que lo descarta y avisa al origen con un ICMP ***Fragmentation needed***, que incluye la MTU que sí cabe: 1400.

`pc1` apunta ese dato. Repite el ping:

```console
$ podman exec rl-pc1 ping -c1 -M do -s 1472 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 1472(1500) bytes of data.
ping: sendmsg: Message too large

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms
$ podman exec rl-pc1 ip route get 10.10.2.10
10.10.2.10 via 10.10.1.254 dev eth0 src 10.10.1.10 uid 0
    cache expires 598sec mtu 1400
$ podman exec rl-pc1 tracepath -n 10.10.2.10
 1?: [LOCALHOST]                      pmtu 1500
 1:  10.10.1.254                                           0.073ms
 1:  10.10.1.254                                           0.019ms
 2:  10.10.1.254                                           0.018ms pmtu 1400
 2:  10.10.2.10                                            0.034ms reached
     Resume: pmtu 1400 hops 2 back 2
$ podman exec rl-pc1 ping -c1 -M do -s 1372 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 1372(1400) bytes of data.
1380 bytes from 10.10.2.10: icmp_seq=1 ttl=63 time=0.096 ms

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.096/0.096/0.096/0.000 ms
```

Esta vez el error es local: `pc1` ya sabe que hacia `srv` caben 1400 bytes (`mtu 1400` en su caché de rutas, durante 10 minutos) y ni lo intenta. Este mecanismo se llama **PMTUD** (*Path MTU Discovery*): el emisor descubre la MTU más pequeña del camino gracias a los avisos ICMP de los routers. TCP lo usa en cada conexión para elegir el tamaño de sus segmentos.

### Paso 6 — El agujero negro: bloquear todo el ICMP

Hay quien bloquea "todo el ICMP" en los firewalls para que no le hagan ping. Simúlalo en el router con una regla de **nftables**, el firewall de Linux (lo verás a fondo en el taller de Seguridad de redes): descartar los avisos *destination unreachable* que el router envía, entre ellos el *Frag needed*. Antes, borra la MTU que `pc1` aprendió:

```console
$ podman exec rl-pc1 ip route flush cache
$ podman exec rl-router nft add table ip filtro
$ podman exec rl-router nft add chain ip filtro salida '{ type filter hook output priority 0; }'
$ podman exec rl-router nft add rule ip filtro salida icmp type destination-unreachable drop
$ podman exec rl-router nft list table ip filtro
table ip filtro {
	chain salida {
		type filter hook output priority filter; policy accept;
		icmp type destination-unreachable drop
	}
}
```

```anatomia
nft add rule ip filtro salida icmp type destination-unreachable drop
nft add rule                 → añade una regla al final de una cadena
ip filtro                    → la tabla filtro, de la familia ip (IPv4)
salida                       → la cadena, enganchada a output: lo que el propio router envía
icmp type destination-unreachable → la condición: mensajes ICMP de destino inalcanzable
drop                         → la acción: descartarlos sin avisar
```

Repite el ping grande:

```console
$ podman exec rl-pc1 ping -c2 -W1 -M do -s 1472 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 1472(1500) bytes of data.

--- 10.10.2.10 ping statistics ---
2 packets transmitted, 0 received, 100% packet loss, time 1016ms
$ podman exec rl-pc1 ping -c2 -W1 -M do -s 1372 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 1372(1400) bytes of data.
1380 bytes from 10.10.2.10: icmp_seq=1 ttl=63 time=0.112 ms
1380 bytes from 10.10.2.10: icmp_seq=2 ttl=63 time=0.090 ms

--- 10.10.2.10 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1027ms
rtt min/avg/max/mdev = 0.090/0.101/0.112/0.011 ms
```

Ni error ni respuesta: **silencio**. Los paquetes pequeños pasan y los grandes desaparecen. Es un **agujero negro de PMTU**, uno de los fallos más desconcertantes de diagnosticar: el ping normal funciona y la web carga a medias, o las conexiones se cuelgan justo cuando hay que enviar datos de verdad. Pasa a menudo con VPNs, cuya MTU es menor.

Quita la regla y comprueba que el aviso vuelve:

```console
$ podman exec rl-router nft delete table ip filtro
$ podman exec rl-pc1 ping -c1 -M do -s 1472 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 1472(1500) bytes of data.
From 10.10.1.254 icmp_seq=1 Frag needed and DF set (mtu = 1400)

--- 10.10.2.10 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms
```

> 🛡️ **En seguridad:** ICMP no es "el ping". Bloquear el *echo* entrante es una decisión razonable; bloquear *destination unreachable* (sobre todo *fragmentation needed*) y *time exceeded* rompe la red. Las guías de firewall (por ejemplo, la RFC 4890 para IPv6) dicen qué tipos dejar pasar.

## Verifica

Deja las MTU del paso 4 (1500 en la LAN, 1400 en la DMZ) y el router sin la tabla `filtro`:

```console
$ bash exercises/05-icmp-mtu/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ ¿Cuál es el ping más grande (el valor de `-s`) que llega de `pc1` a `srv` sin fragmentar? Explica el número.
2. ⭐⭐ Sin `-M do`, un `ping -s 3000` a `srv` funciona. Captúralo en `srv` con `tcpdump -v` y explica cuántos trozos llegan y quién los partió.
3. ⭐⭐ Haz que el router no conteste a los pings (sin firewall: con un ajuste de `sysctl`). ¿Sigue apareciendo en `traceroute`?
4. ⭐⭐⭐ Con nftables, bloquea en el router **solo** los pings dirigidos a él. Comprueba que ya no responde al ping, pero que PMTUD y `traceroute` siguen funcionando.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** La MTU más pequeña del camino, menos las dos cabeceras.
- **2.** Fíjate en `offset` y en `flags [+]` (*more fragments*) de cada línea.
- **3.** `sysctl -a | grep icmp_echo`.
- **4.** Una cadena con `hook input` (lo que llega **para** el router) y la condición `icmp type echo-request`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** 1400 − 20 (IP) − 8 (ICMP) = 1372.
- **2.** `pc1` lo parte en trozos de 1500 (su MTU) y el router vuelve a partir cada uno de 1500 en dos que quepan en 1400.
- **3.** `sysctl -w net.ipv4.icmp_echo_ignore_all=1`. `traceroute` no usa *echo*: se basa en *time exceeded*.
- **4.** `nft add chain ip filtro entrada '{ type filter hook input priority 0; }'` y `nft add rule ip filtro entrada icmp type echo-request drop`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza (después del ejercicio 10)

El bloque 2 sigue con esta misma oficina hasta el ejercicio 10: no borres nada. Si te vas y vuelves otro día, `bash scripts/escenario.sh 05` la deja como al final de este ejercicio. Cuando termines el 10:

```console
$ bash scripts/cleanup.sh -y
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `ping -s N` | Ping con N bytes de datos (+ 28 de cabeceras) |
| `ping -M do` | Prohibir fragmentar (marca DF) |
| `mtr -n -r -c N IP` | Informe de pérdidas y tiempos por salto |
| `tracepath -n IP` | Saltos y MTU del camino (pmtu) |
| `ip link set IFAZ mtu N` | Cambiar la MTU de una interfaz |
| `ip route get IP` | Muestra también la MTU aprendida (`cache … mtu`) |
| `ip route flush cache` | Olvidar lo aprendido (MTU, redirects) |
| `nft add table` / `chain` / `rule`, `nft list table`, `nft delete table` | Una regla de firewall, verla y quitarla |
