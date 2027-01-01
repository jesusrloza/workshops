# 07 · NAT: salir a internet con una sola IP

> **Objetivo:** conectar la oficina a una "internet" simulada. Verás por qué las IPs privadas no pueden salir tal cual, cómo el router las traduce a su IP pública (NAT de origen, *masquerade*), dónde guarda esas traducciones (`conntrack`) y cómo publicar un servidor de la DMZ hacia fuera (NAT de destino). Y comprobarás algo que se olvida a menudo: NAT no es un firewall.

![NAT: pc1 (10.10.1.10) sale por el router, que cambia el origen por su IP pública 198.51.100.2; web solo ve al router. Al revés, el router traduce las conexiones a su puerto 80 hacia srv](../../docs/assets/diagrams/nat.svg)

Sigues con la oficina del 06. Ahora el router tendrá una tercera interfaz, `wan`, hacia una red `rl-isp` que hace de internet: `198.51.100.0/24`, un rango reservado para documentación que no existe en la internet real. Allí vivirá `web`, un servidor "público".

## Antes de empezar

```console
$ bash exercises/07-nat/check.sh --pre
```

Si apagaste los equipos o reiniciaste, la pista te dirá cómo reconstruir la oficina con `bash scripts/escenario.sh 06`.

## Pasos

### Paso 1 — Una tercera pata para el router

Podman solo pone nombre a las interfaces de un equipo al crearlo, así que haz lo que harías con un router físico al que le añades una tarjeta: apágalo, conéctale el cable nuevo y vuelve a configurarlo.

```console
$ bash scripts/red.sh rl-isp
+ podman network create --internal --disable-dns --ipam-driver none --label lab.workshop=redes-linux rl-isp
✔ red rl-isp lista
$ podman rm -f rl-router
rl-router
$ bash scripts/equipo.sh router rl-lan:lan rl-dmz:dmz rl-isp:wan
+ podman run -d --name rl-router --hostname router --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-lan:interface_name=lan --network rl-dmz:interface_name=dmz --network rl-isp:interface_name=wan localhost/rl-net:1
✔ equipo router listo. Entra con:  podman exec -it rl-router sh
$ podman exec -it rl-router sh
router:/# ip addr add 10.10.1.254/24 dev lan
router:/# ip addr add 10.10.2.254/24 dev dmz
router:/# ip addr add 198.51.100.2/24 dev wan
router:/# ip link set lan mtu 1500
router:/# ip link set dmz mtu 1400
router:/# sysctl -w net.ipv4.ip_forward=1
net.ipv4.ip_forward = 1
router:/# ip -br addr
lo               UNKNOWN        127.0.0.1/8 ::1/128
wan@if26         UP             198.51.100.2/24 fe80::f0ed:f2ff:fedd:df05/64
lan@if27         UP             10.10.1.254/24 fe80::4cb0:b5ff:fe9a:f428/64
dmz@if28         UP             10.10.2.254/24 fe80::ec7b:66ff:fee7:a985/64
router:/# exit
```

Las mismas IPs, MTU y reenvío de antes, más la `wan`. Comprueba que la oficina sigue funcionando:

```console
$ podman exec rl-pc1 ping -c2 -W1 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.

--- 10.10.2.10 ping statistics ---
2 packets transmitted, 0 received, 100% packet loss, time 1013ms
$ podman exec rl-pc1 ip neigh
10.10.1.254 dev eth0 lladdr 32:08:9c:b5:82:de REACHABLE
```

No funciona, y es un problema real: `pc1` todavía tiene en su tabla de vecinos la **MAC del router anterior**. El router nuevo tiene la misma IP, pero otra tarjeta, y `pc1` le envía las tramas a una MAC que ya no existe. Se arregla solo cuando la entrada caduca (si has tardado en llegar hasta aquí, puede que tu ping ya funcione), pero hay una forma inmediata: que el router lo anuncie con un **ARP gratuito** (*gratuitous ARP*), una respuesta ARP que nadie ha pedido:

```console
$ podman exec rl-router arping -U -c1 -I lan 10.10.1.254
ARPING 10.10.1.254 from 10.10.1.254 lan
Sent 1 probes (1 broadcast(s))
Received 0 response(s)
$ podman exec rl-router arping -U -c1 -I dmz 10.10.2.254
ARPING 10.10.2.254 from 10.10.2.254 dmz
Sent 1 probes (1 broadcast(s))
Received 0 response(s)
$ podman exec rl-pc1 ip neigh
10.10.1.254 dev eth0 lladdr 4e:b0:b5:9a:f4:28 STALE
$ podman exec rl-pc1 ping -c2 -W1 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.
64 bytes from 10.10.2.10: icmp_seq=1 ttl=63 time=0.052 ms
64 bytes from 10.10.2.10: icmp_seq=2 ttl=63 time=0.081 ms

--- 10.10.2.10 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1045ms
rtt min/avg/max/mdev = 0.052/0.066/0.081/0.014 ms
```

Los equipos de red hacen lo mismo al cambiar una tarjeta o al pasar el control a un router de reserva. Y es exactamente la herramienta del *ARP spoofing*: cualquiera puede anunciar "esta IP soy yo".

### Paso 2 — La internet simulada

```console
$ bash scripts/equipo.sh web rl-isp
+ podman run -d --name rl-web --hostname web --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-isp:interface_name=eth0 localhost/rl-net:1
✔ equipo web listo. Entra con:  podman exec -it rl-web sh
$ podman exec rl-web ip addr add 198.51.100.80/24 dev eth0
$ podman exec rl-web sh -c 'mkdir -p /www && echo "Bienvenido a internet" > /www/index.html'
$ podman exec rl-web httpd -p 80 -h /www
$ podman exec rl-router ping -c1 198.51.100.80
PING 198.51.100.80 (198.51.100.80) 56(84) bytes of data.
64 bytes from 198.51.100.80: icmp_seq=1 ttl=64 time=0.121 ms

--- 198.51.100.80 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.121/0.121/0.121/0.000 ms
```

`web` hace de servidor de internet. Como en la internet real, **no sabe nada de redes privadas**: solo conoce la suya.

### Paso 3 — Sin NAT, la respuesta no sabe volver

```console
$ podman exec -d rl-web tcpdump -U -ni eth0 -c 2 -w /tmp/sin-nat.pcap icmp
$ podman exec rl-pc1 ping -c2 -W1 198.51.100.80
PING 198.51.100.80 (198.51.100.80) 56(84) bytes of data.

--- 198.51.100.80 ping statistics ---
2 packets transmitted, 0 received, 100% packet loss, time 1057ms
$ podman exec rl-web tcpdump -nr /tmp/sin-nat.pcap
reading from file /tmp/sin-nat.pcap, link-type EN10MB (Ethernet), snapshot length 262144
00:41:44.363321 IP 10.10.1.10 > 198.51.100.80: ICMP echo request, id 42090, seq 1, length 64
00:41:45.420046 IP 10.10.1.10 > 198.51.100.80: ICMP echo request, id 42090, seq 2, length 64
$ podman exec rl-web ip route get 10.10.1.10
RTNETLINK answers: Network unreachable
```

El ping **llega** (el router lo reenvía), pero `web` no puede contestar a `10.10.1.10`: es una dirección privada, de las que existen a la vez en millones de redes, y ningún router de internet sabe hacia dónde está. Es el problema de la vuelta del ejercicio 04, pero aquí no se arregla con una ruta: hay que **cambiar la dirección de origen**.

### Paso 4 — *Masquerade*: salir con la IP del router

Con nftables, una tabla `nat` y una regla: lo que salga por `wan`, que salga con la IP de `wan`:

```console
$ podman exec rl-router nft add table ip nat
$ podman exec rl-router nft add chain ip nat postrouting '{ type nat hook postrouting priority srcnat; }'
$ podman exec rl-router nft add rule ip nat postrouting oifname wan masquerade
$ podman exec rl-router nft list table ip nat
table ip nat {
	chain postrouting {
		type nat hook postrouting priority srcnat; policy accept;
		oifname "wan" masquerade
	}
}
```

```anatomia
nft add chain ip nat postrouting '{ type nat hook postrouting priority srcnat; }'
ip nat                       → la tabla nat (el nombre es libre; nat es el convenio)
postrouting                  → el nombre de la cadena (también libre)
type nat                     → una cadena que traduce direcciones, no que filtra
hook postrouting             → se ejecuta justo antes de que el paquete salga, ya decidida la interfaz de salida
priority srcnat              → el orden reservado al NAT de origen
```

`masquerade` es un NAT de origen (**SNAT**) que usa la IP que tenga la interfaz de salida en ese momento: lo normal en un router doméstico, cuya IP pública cambia. Prueba otra vez, capturando en `web`:

```console
$ podman exec -d rl-web tcpdump -U -ni eth0 -c 4 -w /tmp/con-nat.pcap icmp
$ podman exec rl-pc1 ping -c2 198.51.100.80
PING 198.51.100.80 (198.51.100.80) 56(84) bytes of data.
64 bytes from 198.51.100.80: icmp_seq=1 ttl=63 time=0.128 ms
64 bytes from 198.51.100.80: icmp_seq=2 ttl=63 time=0.113 ms

--- 198.51.100.80 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1002ms
rtt min/avg/max/mdev = 0.113/0.120/0.128/0.007 ms
$ podman exec rl-web tcpdump -nr /tmp/con-nat.pcap
reading from file /tmp/con-nat.pcap, link-type EN10MB (Ethernet), snapshot length 262144
00:41:52.993965 IP 198.51.100.2 > 198.51.100.80: ICMP echo request, id 42091, seq 1, length 64
00:41:52.993991 IP 198.51.100.80 > 198.51.100.2: ICMP echo reply, id 42091, seq 1, length 64
00:41:53.996142 IP 198.51.100.2 > 198.51.100.80: ICMP echo request, id 42091, seq 2, length 64
00:41:53.996166 IP 198.51.100.80 > 198.51.100.2: ICMP echo reply, id 42091, seq 2, length 64
$ podman exec rl-pc1 curl -s http://198.51.100.80/
Bienvenido a internet
```

Para `web`, el ping viene del **router** (`198.51.100.2`): `pc1` no aparece por ningún lado. Contesta al router, y el router deshace la traducción y se lo entrega a `pc1`. Lo mismo hace el router de tu casa: es la respuesta al reto 3 del ejercicio 01.

### Paso 5 — `conntrack`: cómo se acuerda el router

¿Cómo sabe el router que la respuesta es para `pc1`? Porque apunta cada conexión que atraviesa el NAT en la tabla de **conntrack** (*connection tracking*):

```console
$ podman exec rl-router conntrack -L
icmp     1 28 src=10.10.1.10 dst=198.51.100.80 type=8 code=0 id=42091 src=198.51.100.80 dst=198.51.100.2 type=0 code=0 id=42091 mark=0 use=1
tcp      6 119 TIME_WAIT src=10.10.1.10 dst=198.51.100.80 sport=37590 dport=80 src=198.51.100.80 dst=198.51.100.2 sport=80 dport=37590 [ASSURED] mark=0 use=1
conntrack v1.4.8 (conntrack-tools): 2 flow entries have been shown.
```

Cada línea tiene dos mitades: el paquete **como salió** de `pc1` (`src=10.10.1.10 dst=198.51.100.80`) y la respuesta **que se espera** (`src=198.51.100.80 dst=198.51.100.2`). Cuando llega una respuesta que encaja con la segunda mitad, el router la traduce a la primera. El número de después del protocolo (`28`, `119`) son los segundos que le quedan a la entrada antes de olvidarse; la conexión TCP está en `TIME_WAIT`, como viste en el 06.

Si varios equipos usan el mismo puerto de origen, el router cambia también el **puerto**. Así, una sola IP pública sirve a toda la oficina.

### Paso 6 — DNAT: publicar la web de la DMZ

Al revés: que desde internet se pueda llegar a la web de `srv`. Hoy, `web` solo ve al router, y el router no tiene ninguna web:

```console
$ podman exec rl-web curl -sS --max-time 3 http://198.51.100.2/
curl: (7) Failed to connect to 198.51.100.2 port 80 after 0 ms: Could not connect to server
```

Un NAT de **destino** (**DNAT**, o *port forwarding*): lo que llegue por `wan` al puerto 80, que vaya a `srv`. Se aplica en cuanto entra el paquete, antes de decidir la ruta (`prerouting`):

```console
$ podman exec rl-router nft add chain ip nat prerouting '{ type nat hook prerouting priority dstnat; }'
$ podman exec rl-router nft add rule ip nat prerouting iifname wan tcp dport 80 dnat to 10.10.2.10
$ podman exec rl-web curl -s http://198.51.100.2/
Hola desde srv
$ podman exec rl-router conntrack -L -p tcp --dport 80
tcp      6 119 TIME_WAIT src=198.51.100.80 dst=198.51.100.2 sport=57344 dport=80 src=10.10.2.10 dst=198.51.100.80 sport=80 dport=57344 [ASSURED] mark=0 use=1
tcp      6 111 TIME_WAIT src=10.10.1.10 dst=198.51.100.80 sport=37590 dport=80 src=198.51.100.80 dst=198.51.100.2 sport=80 dport=37590 [ASSURED] mark=0 use=1
conntrack v1.4.8 (conntrack-tools): 2 flow entries have been shown.
```

La primera línea es la nueva: `web` llamó a `198.51.100.2`, y la respuesta se espera **de `10.10.2.10`**. Esta vez se cambió el destino, no el origen.

> 💡 **Tip:** cuando publicas un puerto con Podman como root (`sudo podman run -p 8080:80`), netavark crea reglas DNAT en nftables, como la de este paso. En modo rootless no puede tocar el firewall de tu máquina: un programa de tu usuario (`pasta`) recibe las conexiones y las pasa a la red de los contenedores.

### Paso 7 — NAT no es un firewall

Desde internet no se llega a la LAN... ¿o sí?

```console
$ podman exec rl-web ping -c1 -W1 10.10.1.10
ping: connect: Network unreachable
```

Solo porque `web` no tiene ruta hacia `10.10.0.0/16`. Pero cualquiera que esté en la misma red que tu `wan` (otro cliente de tu operador, el propio operador) puede añadírsela:

```console
$ podman exec rl-web ip route add 10.10.0.0/16 via 198.51.100.2
$ podman exec rl-web ping -c1 10.10.1.10
PING 10.10.1.10 (10.10.1.10) 56(84) bytes of data.
64 bytes from 10.10.1.10: icmp_seq=1 ttl=63 time=0.132 ms

--- 10.10.1.10 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.132/0.132/0.132/0.000 ms
$ podman exec rl-web nc -zv 10.10.2.10 80
Connection to 10.10.2.10 80 port [tcp/http] succeeded!
```

El router reenvía todo lo que le llega, venga de donde venga: el NAT solo cambia direcciones, no decide qué pasa. Lo que protege una red es un **firewall** con una política clara ("desde fuera, solo lo publicado"). Lo construyes en el reto 4, y a fondo en el taller de Seguridad de redes. Quita la ruta:

```console
$ podman exec rl-web ip route del 10.10.0.0/16 via 198.51.100.2
```

## Verifica

Deja el router con sus tres interfaces, `web` en la internet simulada (sin ruta hacia la oficina), el *masquerade* y el DNAT del puerto 80:

```console
$ bash exercises/07-nat/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ `pc2` no puede entrar en la web de internet. ¿Por qué, si el NAT está puesto? Arréglalo y vuelve a dejarlo como estaba.
2. ⭐⭐ Publica también la web de `srv` en el puerto **8080** de la `wan` (que desde fuera sea `198.51.100.2:8080`, pero llegue al 80 de `srv`). Después, borra solo esa regla.
3. ⭐⭐ Cuando `web` entra por el DNAT, ¿qué IP de origen ve `srv`? ¿Por qué no hace falta *masquerade* para que la respuesta vuelva?
4. ⭐⭐⭐ Cierra el agujero del paso 7: que desde `wan` solo entren las respuestas a conexiones de la oficina y lo publicado con DNAT. Comprueba que el truco de la ruta ya no funciona, pero que `pc1` sigue navegando y la web de `srv` sigue publicada.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `ip route` en `pc2`: en el 04 le pusiste una ruta concreta, no una por defecto.
- **2.** `dnat to IP:PUERTO`. Para borrar una regla concreta, necesitas su número: `nft -a list chain …`.
- **3.** Captura en `srv` mientras `web` hace el `curl`. ¿Por dónde sale la respuesta de `srv`?
- **4.** Una cadena con `hook forward` en la que conntrack decide: `ct state established,related` (respuestas) y `ct status dnat` (lo que entró por un DNAT).

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `podman exec rl-pc2 ip route add default via 10.10.1.254`; para deshacerlo, `ip route del default`.
- **2.** `nft add rule ip nat prerouting iifname wan tcp dport 8080 dnat to 10.10.2.10:80`. Para borrarla, `nft delete rule ip nat prerouting handle N`.
- **3.** `srv` ve la IP real de `web` (`198.51.100.80`). Su ruta por defecto es el router, que tiene la conexión en conntrack y deshace la traducción.
- **4.** En una tabla `filtro` con una cadena `forward`: `ct state established,related accept`, `iifname wan ct status dnat accept` e `iifname wan drop`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza (después del ejercicio 10)

El bloque 2 sigue con esta oficina: no borres nada. `bash scripts/escenario.sh 07` la deja como al final de este ejercicio. Cuando termines el 10:

```console
$ bash scripts/cleanup.sh -y
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `arping -U -c1 -I IFAZ IP` | ARP gratuito: anunciar "esta IP es mía, con esta MAC" |
| `nft add table ip nat` | Tabla para las reglas de NAT |
| `nft add chain ip nat postrouting '{ type nat hook postrouting priority srcnat; }'` | Cadena de NAT de origen |
| `nft add rule ip nat postrouting oifname wan masquerade` | Salir con la IP de la `wan` |
| `nft add chain ip nat prerouting '{ type nat hook prerouting priority dstnat; }'` | Cadena de NAT de destino |
| `nft add rule ip nat prerouting iifname wan tcp dport 80 dnat to IP[:PUERTO]` | Publicar un servicio interno |
| `nft -a list chain …` / `nft delete rule … handle N` | Ver los números de regla / borrar una |
| `conntrack -L [-p tcp --dport N]` | Conexiones que sigue el router (y sus traducciones) |
