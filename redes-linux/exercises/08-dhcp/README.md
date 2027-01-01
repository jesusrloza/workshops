# 08 · DHCP: que cada equipo se configure solo

> **Objetivo:** montar un servidor DHCP en el router para que los equipos nuevos de la LAN reciban solos su IP, su puerta de enlace y su DNS. Verás los cuatro mensajes del protocolo (el DORA), dónde apunta el servidor cada préstamo, y por qué un servidor DHCP falso en la red es un problema serio.

![DHCP: pc3, sin IP, pregunta a todos (Discover); el router ofrece una IP (Offer); pc3 la pide (Request) y el router la confirma (ACK)](../../docs/assets/diagrams/dhcp.svg)

Hasta ahora has configurado cada equipo a mano: IP, prefijo, ruta por defecto. En una oficina con cien equipos, o con portátiles que entran y salen, eso no escala. Para eso está DHCP. Sigues con la oficina del 07.

## Antes de empezar

```console
$ bash exercises/08-dhcp/check.sh --pre
```

Si apagaste los equipos o reiniciaste, la pista te dirá cómo reconstruir la oficina con `bash scripts/escenario.sh 07`.

## Pasos

### Paso 1 — Un equipo recién llegado

```console
$ bash scripts/equipo.sh pc3 rl-lan
+ podman run -d --name rl-pc3 --hostname pc3 --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-lan:interface_name=eth0 localhost/rl-net:1
✔ equipo pc3 listo. Entra con:  podman exec -it rl-pc3 sh
$ podman exec rl-pc3 ip -br addr
lo               UNKNOWN        127.0.0.1/8 ::1/128
eth0@if56        UP             fe80::349d:49ff:fe89:e41d/64
$ podman exec rl-pc3 ping -c1 -W1 10.10.2.10
ping: connect: Network unreachable
$ podman exec rl-pc3 cat /etc/resolv.conf
cat: can't open '/etc/resolv.conf': No such file or directory
```

`pc3` está enchufado al switch, pero no tiene IPv4, ni rutas, ni DNS (el archivo `/etc/resolv.conf`, donde un Linux apunta sus servidores DNS, ni existe). Lo mismo que un portátil que acabas de conectar a la red.

### Paso 2 — El servidor DHCP

Usarás **dnsmasq**, un servidor DHCP y DNS pequeño que llevan muchos routers domésticos. Su configuración está en [`dhcp.conf`](dhcp.conf):

```console
$ cat exercises/08-dhcp/dhcp.conf
# DHCP de la oficina (dnsmasq). Solo DHCP: el DNS llega en el ejercicio 09.
port=0                          # sin servidor DNS
interface=lan                   # atiende solo a la LAN
bind-interfaces
dhcp-range=10.10.1.100,10.10.1.150,255.255.255.0,1h   # el pool: 51 direcciones, prestadas 1 hora
dhcp-option=option:router,10.10.1.254                  # puerta de enlace
dhcp-option=option:dns-server,10.10.1.254              # DNS (lo montas en el 09)
dhcp-leasefile=/var/lib/misc/dnsmasq.leases
log-dhcp
log-facility=/var/log/dnsmasq.log
```

- **El pool** (`dhcp-range`): las direcciones que puede prestar, de la `.100` a la `.150`. Las IPs fijas de la oficina (`.10`, `.20`, `.254`) quedan fuera, para que nunca se repartan dos veces.
- **El préstamo** (*lease*) dura una hora: el cliente debe renovarlo antes de que caduque, o la IP vuelve al pool.
- **Las opciones**: además de la IP, el servidor le dice al cliente su puerta de enlace y su DNS.

Cópialo al router y arranca el servidor:

```console
$ podman cp exercises/08-dhcp/dhcp.conf rl-router:/etc/dhcp.conf
$ podman exec rl-router dnsmasq --conf-file=/etc/dhcp.conf
$ podman exec rl-router ss -ulnp
State  Recv-Q Send-Q Local Address:Port Peer Address:PortProcess
UNCONN 0      0        0.0.0.0%lan:67        0.0.0.0:*
```

El servidor escucha en el puerto **UDP 67**, solo en la interfaz `lan` (`%lan`). `dnsmasq` se queda en segundo plano él solo.

### Paso 3 — El DORA

Captura en el router mientras `pc3` pide una IP con `udhcpc`, el cliente DHCP de busybox:

```console
$ podman exec -d rl-router tcpdump -U -ni lan -c 6 -w /tmp/dhcp.pcap port 67 or port 68
$ podman exec rl-pc3 udhcpc -i eth0 -f -q -n
udhcpc: started, v1.37.0
udhcpc: broadcasting discover
udhcpc: broadcasting discover
udhcpc: broadcasting select for 10.10.1.109, server 10.10.1.254
udhcpc: lease of 10.10.1.109 obtained from 10.10.1.254, lease time 3600
$ podman exec rl-router tshark -r /tmp/dhcp.pcap
    1   0.000000      0.0.0.0 → 255.255.255.255 DHCP 342 DHCP Discover - Transaction ID 0xf1cab13e
    2   3.005102  10.10.1.254 → 10.10.1.109  DHCP 342 DHCP Offer    - Transaction ID 0xf1cab13e
    3   3.013967      0.0.0.0 → 255.255.255.255 DHCP 342 DHCP Discover - Transaction ID 0xf1cab13e
    4   3.014140  10.10.1.254 → 10.10.1.109  DHCP 342 DHCP Offer    - Transaction ID 0xf1cab13e
    5   3.037012      0.0.0.0 → 255.255.255.255 DHCP 342 DHCP Request  - Transaction ID 0xf1cab13e
    6   3.041541  10.10.1.254 → 10.10.1.109  DHCP 342 DHCP ACK      - Transaction ID 0xf1cab13e
```

```anatomia
udhcpc -i eth0 -f -q -n
-i eth0                      → la interfaz que hay que configurar
-f                           → en primer plano (si no, se queda en segundo plano para renovar el préstamo)
-q                           → termina en cuanto consigue la IP
-n                           → y si no la consigue, termina con error en vez de seguir intentándolo para siempre
```

Aquí `tshark` resume mejor que `tcpdump`: cada línea dice qué mensaje DHCP es. Los cuatro pasos, **DORA**:

| Mensaje | De → a | Qué dice |
|---|---|---|
| **D**iscover | `0.0.0.0` → `255.255.255.255` | "¿Hay algún servidor DHCP?". `pc3` aún no tiene IP, así que sale desde `0.0.0.0` y por broadcast, a todos |
| **O**ffer | router → `10.10.1.109` | "Te ofrezco la `10.10.1.109`" |
| **R**equest | `0.0.0.0` → `255.255.255.255` | "Acepto la `10.10.1.109` de este servidor". Otra vez por broadcast: si hubiera varios servidores, así se enteran todos de cuál ganó |
| **A**CK | router → `10.10.1.109` | "Confirmado: es tuya durante una hora, con estas opciones" |

¿Por qué hay **dos** Discover y el Offer tarda 3 segundos? Antes de ofrecer una IP, `dnsmasq` le hace un ping para comprobar que nadie la está usando ya (algún equipo con esa IP puesta a mano). Mientras tanto, `udhcpc` se impacienta y repite el Discover. Recuerda este detalle para el reto 4.

### Paso 4 — Lo que recibió `pc3`

```console
$ podman exec rl-pc3 ip -br addr
lo               UNKNOWN        127.0.0.1/8 ::1/128
eth0@if56        UP             10.10.1.109/24 fe80::349d:49ff:fe89:e41d/64
$ podman exec rl-pc3 ip route
default via 10.10.1.254 dev eth0 metric 202
10.10.1.0/24 dev eth0 proto kernel scope link src 10.10.1.109
$ podman exec rl-pc3 cat /etc/resolv.conf
nameserver 10.10.1.254
```

IP con su prefijo, ruta por defecto hacia el router y servidor DNS. `udhcpc` recibe los datos y un script (`/usr/share/udhcpc/default.script`) los aplica con los mismos comandos `ip` que tú usaste en los ejercicios anteriores.

Falta una cosa: la MTU de la LAN (ejercicio 05). DHCP puede enviarla (es la opción 26), pero el cliente de busybox no la aplica. Pónsela a mano:

```console
$ podman exec rl-pc3 ip link set eth0 mtu 1500
$ podman exec rl-pc3 curl -s http://10.10.2.10/
Hola desde srv
$ podman exec rl-pc3 curl -s http://198.51.100.80/
Bienvenido a internet
```

`pc3` llega a la DMZ y a internet sin que le hayas configurado nada más.

### Paso 5 — El lado del servidor

```console
$ podman exec rl-router cat /var/lib/misc/dnsmasq.leases
1796694400 36:9d:49:89:e4:1d 10.10.1.109 * 01:36:9d:49:89:e4:1d
$ podman exec rl-router grep -E 'DHCP(DISCOVER|OFFER|REQUEST|ACK)' /var/log/dnsmasq.log
Dec  8 00:46:39 dnsmasq-dhcp[21]: 4056592702 DHCPDISCOVER(lan) 36:9d:49:89:e4:1d
Dec  8 00:46:39 dnsmasq-dhcp[21]: 4056592702 DHCPOFFER(lan) 10.10.1.109 36:9d:49:89:e4:1d
Dec  8 00:46:39 dnsmasq-dhcp[21]: 4056592702 DHCPDISCOVER(lan) 36:9d:49:89:e4:1d
Dec  8 00:46:39 dnsmasq-dhcp[21]: 4056592702 DHCPOFFER(lan) 10.10.1.109 36:9d:49:89:e4:1d
Dec  8 00:46:40 dnsmasq-dhcp[21]: 4056592702 DHCPREQUEST(lan) 10.10.1.109 36:9d:49:89:e4:1d
Dec  8 00:46:40 dnsmasq-dhcp[21]: 4056592702 DHCPACK(lan) 10.10.1.109 36:9d:49:89:e4:1d
```

El archivo de **préstamos** tiene una línea por cliente: cuándo caduca (en segundos desde 1970), la MAC, la IP prestada, el nombre del equipo (`*`: no lo dijo) y su identificador. El **log** cuenta la misma historia que la captura.

> 🛡️ **En seguridad:** el registro de préstamos de DHCP es una de las primeras fuentes en una investigación: dice qué equipo (qué MAC) tenía cada IP a cada hora. Por eso los servidores DHCP de las empresas guardan su log durante meses.

## Verifica

Deja el servidor DHCP en marcha en el router y `pc3` con una IP prestada por él:

```console
$ bash exercises/08-dhcp/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Quítale la IP a `pc3` y vuelve a pedirla. ¿Te da la misma? ¿Por qué?
2. ⭐⭐ Haz una **reserva**: que `pc3` reciba siempre la `10.10.1.50`, aunque esté fuera del pool. Después, quítala.
3. ⭐⭐ Reduce el pool a dos direcciones y conecta tres equipos nuevos que pidan IP. ¿Qué le pasa al tercero? Después, vuelve a dejar el pool como estaba y borra esos equipos.
4. ⭐⭐⭐ Monta en `pc2` un **servidor DHCP falso** que reparta IPs de la `.200` a la `.210` y se anuncie a sí mismo como puerta de enlace y DNS. Conecta un `pc4` nuevo y pide IP. ¿Quién gana? ¿Qué podría hacer `pc2` con el tráfico de `pc4`?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `ip addr flush dev eth0` y otra vez `udhcpc`. ¿Qué apunta el servidor de cada cliente en los préstamos?
- **2.** La opción `dhcp-host=` de dnsmasq. Para que lea la configuración nueva, hay que reiniciarlo (`pkill dnsmasq` y arrancarlo otra vez).
- **3.** Cambia `dhcp-range` en `/etc/dhcp.conf` del router y reinícialo. Mira el log de dnsmasq.
- **4.** `dnsmasq --help`: puedes pasarle todo por la línea de comandos en vez de un archivo. Recuerda los 3 segundos del paso 3: busca la opción para que no haga ese ping.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** Sí: el servidor recuerda la MAC (y el identificador de cliente) y, si la IP sigue libre, le devuelve la misma.
- **2.** `echo dhcp-host=MAC,10.10.1.50 >> /etc/dhcp.conf` en el router (la MAC de `pc3` sale en `ip link show eth0`), reinicia `dnsmasq`, `ip addr flush dev eth0` en `pc3` y `udhcpc`. Para quitarla, `sed -i '/^dhcp-host=/d' /etc/dhcp.conf` y reinicia.
- **3.** `dhcp-range=10.10.1.100,10.10.1.101,255.255.255.0,1h`. El tercero no consigue IP, y el log dice `no address available`.
- **4.** `dnsmasq --port=0 --interface=eth0 --bind-interfaces --no-ping --dhcp-range=10.10.1.200,10.10.1.210,1h --dhcp-option=option:router,10.10.1.20 --dhcp-option=option:dns-server,10.10.1.20`. Gana el falso: contesta antes porque no comprueba la IP.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza (después del ejercicio 10)

El bloque 2 sigue con esta oficina: no borres nada. `bash scripts/escenario.sh 08` la deja como al final de este ejercicio. Cuando termines el 10:

```console
$ bash scripts/cleanup.sh -y
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `dnsmasq --conf-file=ARCHIVO` | Arrancar dnsmasq con una configuración |
| `pkill dnsmasq` | Pararlo (para reiniciar: pararlo y arrancarlo) |
| `udhcpc -i eth0 -f -q -n` | Pedir una IP por DHCP y terminar |
| `ip addr flush dev eth0` | Quitar todas las IPs de una interfaz |
| `tshark -r F.pcap` | Resumen de una captura, protocolo a protocolo (DHCP Discover, Offer…) |
| `cat /var/lib/misc/dnsmasq.leases` | Préstamos que ha dado el servidor |
| `/etc/resolv.conf` | Los servidores DNS que usa un Linux |
