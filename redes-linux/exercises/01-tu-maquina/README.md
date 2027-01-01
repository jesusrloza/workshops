# 01 · Tu máquina en la red

> **Objetivo:** leer la configuración de red de tu propia máquina: interfaces, direcciones, rutas, vecinos, puertos abiertos y DNS. Es lo primero que se mira al diagnosticar un problema de red y al auditar un equipo.

Este ejercicio **solo lee**: ningún comando cambia nada. Las salidas de ejemplo son de una máquina cualquiera; **las tuyas serán distintas**, y de eso se trata: al final apuntas tus valores y `check.sh` los compara con tu máquina real.

> ⚠️ **Tus IPs y MACs son datos de tu red.** No hace falta compartirlos con nadie para hacer el ejercicio, y el archivo de respuestas no se sube al repositorio (`.gitignore`).

## Antes de empezar

```console
$ bash exercises/01-tu-maquina/check.sh --pre
```

Comprueba que tienes `ip` y `ss` (paquete `iproute2`). Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Las interfaces

Una **interfaz** es una "tarjeta de red", física o virtual: por donde entran y salen los paquetes.

```console
$ ip -br link
lo               UNKNOWN        00:00:00:00:00:00 <LOOPBACK,UP,LOWER_UP>
enp1s0           UP             3c:52:82:4a:10:7e <BROADCAST,MULTICAST,UP,LOWER_UP>
wlp2s0           DOWN           a4:c3:f0:85:2d:19 <BROADCAST,MULTICAST>
```

Cómo leerla:

- **Nombre:** `lo` es el *loopback*. Los nombres de las físicas dicen qué son y dónde están: `en` = Ethernet (cable), `wl` = WiFi, y `p1s0` es su posición en el bus PCI. Puedes ver también interfaces virtuales: `docker0`, `virbr0`, `tun0` (una VPN)…
- **Estado:** `UP` (enchufada y activa), `DOWN` (apagada o sin cable).
- **MAC:** la dirección física de la tarjeta (capa 2), 6 bytes en hexadecimal.
- **Flags:** `LOWER_UP` significa que hay señal (cable conectado, WiFi asociada).

### Paso 2 — Las direcciones IP

```console
$ ip -br addr
lo               UNKNOWN        127.0.0.1/8 ::1/128
enp1s0           UP             192.168.1.37/24 fe80::3e52:82ff:fe4a:107e/64
wlp2s0           DOWN
```

`192.168.1.37/24` son **dos datos**: la dirección (`192.168.1.37`) y el **prefijo** (`/24`), que dice qué parte de la dirección es "la red" y cuál "el equipo". Con `/24`, todas las `192.168.1.x` están en tu misma red. Lo verás a fondo en el ejercicio 02.

`fe80::…` es una dirección IPv6 de enlace local: solo vale dentro del mismo switch.

### Paso 3 — La tabla de rutas

Cada vez que tu máquina envía un paquete, consulta su **tabla de rutas** para decidir por dónde lo manda:

```console
$ ip route
default via 192.168.1.1 dev enp1s0 proto dhcp src 192.168.1.37 metric 100
192.168.1.0/24 dev enp1s0 proto kernel scope link src 192.168.1.37 metric 100
```

```anatomia
default via 192.168.1.1 dev enp1s0 proto dhcp src 192.168.1.37 metric 100
default                      → la ruta por defecto: para cualquier destino que no tenga una ruta más concreta
via 192.168.1.1              → se le entrega a este router: tu puerta de enlace (gateway)
dev enp1s0                   → saliendo por esta interfaz
proto dhcp                   → quién puso la ruta: el servidor DHCP de tu red (kernel = automática, static = a mano)
src 192.168.1.37             → con esta IP de origen
metric 100                   → la preferencia si hay varias rutas al mismo destino: gana la menor
```

La segunda línea dice que la red `192.168.1.0/24` está **directamente conectada** a `enp1s0` (no lleva `via`): a esos equipos se les habla directamente, sin pasar por un router.

### Paso 4 — Pregunta a la tabla: ¿por dónde iría este paquete?

```console
$ ip route get 1.1.1.1
1.1.1.1 via 192.168.1.1 dev enp1s0 src 192.168.1.37 uid 1000
    cache
$ ip route get 192.168.1.50
192.168.1.50 dev enp1s0 src 192.168.1.37 uid 1000
    cache
```

`ip route get` no envía nada: te dice qué decidiría el kernel. Hacia `1.1.1.1` (internet), por el gateway. Hacia `192.168.1.50` (tu red), directo, sin `via`.

### Paso 5 — Los vecinos (ARP)

Para entregar un paquete en la red local, tu máquina necesita la **MAC** del destino (o la del gateway). La averigua con ARP y la guarda un rato en la **tabla de vecinos**:

```console
$ ip neigh
192.168.1.1 dev enp1s0 lladdr 9c:53:22:0b:7a:e1 REACHABLE
192.168.1.44 dev enp1s0 lladdr 18:31:bf:6c:02:d8 STALE
```

`lladdr` (*link-layer address*) es la MAC. `REACHABLE` = confirmada hace poco; `STALE` = vieja (se volverá a comprobar si hace falta). Si tu gateway no aparece, haz `ping -c1` a su IP y vuelve a mirar.

> 💡 **Tip:** en seguridad, esta tabla importa: el ataque *ARP spoofing* consiste en que otro equipo de tu red responda "la MAC del gateway soy yo" para interceptar tu tráfico. Lo verás en el taller de Seguridad de redes.

### Paso 6 — Qué escucha tu máquina

Un **puerto** identifica a un programa dentro de un equipo. `ss` lista los que están **escuchando** (esperando conexiones):

```console
$ ss -tln
State   Recv-Q  Send-Q   Local Address:Port   Peer Address:Port
LISTEN  0       4096     127.0.0.53%lo:53          0.0.0.0:*
LISTEN  0       4096         127.0.0.1:631         0.0.0.0:*
LISTEN  0       128            0.0.0.0:22          0.0.0.0:*
LISTEN  0       4096             [::1]:631            [::]:*
```

`-t` TCP, `-l` solo los que escuchan, `-n` números en vez de nombres. Lo más importante es **en qué dirección** escucha cada uno:

| Dirección local | Quién puede conectarse |
|---|---|
| `127.0.0.1`, `[::1]` | solo tu propia máquina |
| `0.0.0.0`, `[::]`, `*` | **cualquiera** que llegue a tu máquina por la red |
| una IP concreta | quien llegue por esa interfaz |

En el ejemplo: el DNS local (`:53`) y la impresión (`:631`) solo escuchan dentro; **SSH (`:22`) está expuesto a toda la red**. Revisar esto es una de las primeras cosas que hace una auditoría.

> 🐚 **Shell · combinar opciones:** `ss -tln` es lo mismo que `ss -t -l -n`. Con `-u` ves UDP y con `-p` el programa que tiene cada puerto (los de otros usuarios solo se ven con `sudo`).

### Paso 7 — Qué DNS usas

El DNS traduce nombres (`podman.io`) a IPs. En Ubuntu, los programas preguntan a un resolvedor local (`systemd-resolved`), que a su vez pregunta a los servidores DNS de tu red:

```console
$ cat /etc/resolv.conf
nameserver 127.0.0.53
options edns0 trust-ad
search .
$ resolvectl dns
Global:
Link 2 (enp1s0): 192.168.1.1
```

`127.0.0.53` es el resolvedor local (por eso lo viste escuchando en el paso 6). Los servidores "de verdad" son los de `resolvectl dns`: aquí, el propio router de casa. Si no tienes `resolvectl`, el servidor está directamente en `/etc/resolv.conf`.

```console
$ getent hosts localhost
::1             localhost
```

Antes de preguntar al DNS, el sistema mira `/etc/hosts`: por eso `localhost` se resuelve sin red.

### Paso 8 — Apunta tus respuestas

Copia la plantilla y rellénala con **tus** valores:

```console
$ cp exercises/01-tu-maquina/respuestas.plantilla exercises/01-tu-maquina/respuestas.txt
$ nano exercises/01-tu-maquina/respuestas.txt
```

## Verifica

```console
$ bash exercises/01-tu-maquina/check.sh
```

`check.sh` calcula cada valor en tu máquina y lo compara con lo que escribiste. Si no tienes conexión de red, las preguntas de gateway y vecinos no se pueden responder: el script te lo dirá.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ ¿Cuántos puertos **UDP** escuchan en tu máquina para cualquier dirección (`0.0.0.0` o `[::]`)?
2. ⭐⭐ Muestra **solo** la dirección IPv4 de tu interfaz principal, sin nada más (para usarla en un script).
3. ⭐⭐ ¿Qué IP **pública** te ve internet? ¿Coincide con la del paso 2? ¿Por qué?
4. ⭐⭐⭐ Encuentra qué programa escucha en un puerto que esté expuesto a toda la red (si lo hay) y decide si debería estarlo.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** El paso 6 con `-u` en lugar de `-t`.
- **2.** `ip` tiene una salida de una línea por dirección (`-o`) y puede filtrar por familia (`-4`) y por interfaz (`dev`).
- **3.** Hay servicios web que te devuelven tu IP: `curl ifconfig.me`. Piensa en el router de tu casa u oficina.
- **4.** `ss -p` (con `sudo` para ver los de otros usuarios).

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `ss -Huln | grep -cE '(0\.0\.0\.0|\[::\]|\*):'`.
- **2.** `ip -4 -o addr show dev enp1s0 | awk '{print $4}' | cut -d/ -f1`.
- **3.** No coincide: tu IP de la red local es privada y tu router hace **NAT**: sale a internet con su IP pública. Lo montas tú en el ejercicio 07.
- **4.** `sudo ss -tlnp` y busca las líneas con `0.0.0.0` o `[::]`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ rm exercises/01-tu-maquina/respuestas.txt
```

(O déjalo: no ocupa nada y no se sube al repositorio.)

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `ip -br link` / `ip -br addr` | Interfaces / direcciones, en resumen |
| `ip route` | Tabla de rutas |
| `ip route get DESTINO` | Por dónde iría un paquete hacia DESTINO |
| `ip neigh` | Tabla de vecinos (ARP): IP → MAC |
| `ss -tln` / `ss -uln` | Puertos TCP / UDP escuchando |
| `resolvectl dns`, `/etc/resolv.conf` | Servidores DNS |
| `getent hosts NOMBRE` | Resolver un nombre como lo hacen los programas |
