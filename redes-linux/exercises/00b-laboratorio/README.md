# 00b · El laboratorio: equipos, switches y cómo entrar en ellos

> **Objetivo:** construir la imagen de los equipos, crear tu primer switch y tus primeros dos equipos, entrar en ellos y moverte por el laboratorio. Es la base de todos los ejercicios.

En este taller **no tocas la red de tu máquina**. Cada equipo (un PC, un router, un servidor) es un contenedor de Podman con su propia pila de red: sus interfaces, sus IPs, sus rutas y su firewall. Cada red del laboratorio es un switch virtual que solo conecta a los equipos que enchufes en él. Nada sale a internet y no hace falta `sudo`.

![El laboratorio: cada equipo es un contenedor con su propia pila de red; cada red rl-* es un switch](../../docs/assets/diagrams/laboratorio.svg)

> 🐳 **¿No has usado Podman?** No pasa nada: aquí tienes lo justo. Si quieres más, el [taller de Podman](../../../podman/README.md) (ejercicios 01 y 02) lo cuenta con calma.

## Antes de empezar

```console
$ bash exercises/00b-laboratorio/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (equipos o redes con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Revisa tu máquina

Todos los comandos del taller se ejecutan **desde la carpeta `redes-linux/`**.

```console
$ bash scripts/doctor.sh
```

Lo único imprescindible es Podman en modo rootless. Que la imagen `localhost/rl-net:1` falte es normal: la construyes ahora.

### Paso 2 — Construye la imagen de los equipos

Todos los equipos usan la misma imagen: un Alpine Linux con las herramientas de red del taller (`ip`, `ping`, `tcpdump`, `nft`, `dig`, `dnsmasq`, FRR…). Se descarga y se construye **una sola vez**; después el taller funciona sin internet.

```console
$ podman build -t localhost/rl-net:1 rl-net/
STEP 1/4: FROM docker.io/library/alpine:3.22
STEP 2/4: RUN apk add --no-cache       iproute2 iproute2-ss iputils …
…
COMMIT localhost/rl-net:1
Successfully tagged localhost/rl-net:1
961e6a257e0bc357cd5459c01f4fb6ab9f8a29ca04e53600bec72249c0de6a9f
$ podman image ls localhost/rl-net
REPOSITORY        TAG         IMAGE ID      CREATED         SIZE
localhost/rl-net  1           961e6a257e0b  10 seconds ago  193 MB
```

La receta está en [`rl-net/Containerfile`](../../rl-net/Containerfile): ábrela, son diez líneas.

### Paso 3 — Crea un switch

Una red de Podman es, por dentro, un *bridge* de Linux: un switch virtual. Creamos uno **lo más tonto posible**, para que todo lo que pase en él lo hagas tú:

```console
$ podman network create --internal --disable-dns --ipam-driver none --label lab.workshop=redes-linux rl-lan
rl-lan
```

```anatomia
podman network create --internal --disable-dns --ipam-driver none --label lab.workshop=redes-linux rl-lan
--internal                   → sin salida a internet: lo que pase aquí, se queda aquí
--disable-dns                → sin el DNS automático de Podman: los nombres los resolverás tú (ejercicio 09)
--ipam-driver none           → Podman no reparte IPs: cada equipo empieza sin dirección y se la pones tú
--label lab.workshop=redes-linux → una etiqueta para que cleanup.sh sepa que es del taller
rl-lan                       → el nombre: todo lo del taller empieza por rl-
```

> 💡 **Tip:** en un taller de Podman normal **no** usarías estas opciones: Podman te daría IP, DNS y salida a internet automáticamente. Aquí las quitamos a propósito, porque el objetivo es aprender a hacer eso a mano.

### Paso 4 — Crea tu primer equipo

```console
$ podman run -d --name rl-pc1 --hostname pc1 --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-lan:interface_name=eth0 localhost/rl-net:1
e8ae8e6d35650ca54396309f650b0788519ac97224b581ed116cf8db1b6af906
```

```anatomia
podman run -d --name rl-pc1 --hostname pc1 --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-lan:interface_name=eth0 localhost/rl-net:1
-d                           → en segundo plano: el equipo queda "encendido"
--name rl-pc1                → el nombre del contenedor, para Podman
--hostname pc1               → el nombre del equipo, el que verás en su prompt
--cap-add NET_ADMIN,NET_RAW  → permisos para configurar su red (IPs, rutas, firewall) y para ping y tcpdump
--security-opt unmask=/proc/sys → permite cambiar sus ajustes de red con sysctl, como en una máquina real
--label lab.workshop=redes-linux → la etiqueta del taller
--dns none                   → sin /etc/resolv.conf: el equipo no sabe de ningún DNS hasta que se lo digas (ejercicios 08 y 09)
--network rl-lan:interface_name=eth0 → el cable: enchufado al switch rl-lan, con una interfaz llamada eth0
localhost/rl-net:1           → la imagen del paso 2
```

Esos permisos valen **solo dentro del equipo**: el contenedor sigue corriendo como tu usuario, sin root real, y no puede tocar la red de tu máquina.

### Paso 5 — Entra en el equipo

```console
$ podman exec -it rl-pc1 sh
pc1:/# hostname
pc1
pc1:/# ip -br link
lo               UNKNOWN        00:00:00:00:00:00 <LOOPBACK,UP,LOWER_UP>
eth0@if4         UP             92:71:b7:5d:37:cd <BROADCAST,MULTICAST,UP,LOWER_UP>
pc1:/# ip -br addr
lo               UNKNOWN        127.0.0.1/8 ::1/128
eth0@if4         UP             fe80::9071:b7ff:fe5d:37cd/64
pc1:/# exit
```

El prompt cambia a `pc1:/#`: estás **dentro** de pc1 (el `#` indica que eres root dentro del equipo). Tiene dos interfaces:

- `lo` (*loopback*): la red interna del propio equipo, siempre `127.0.0.1`.
- `eth0`: el cable al switch, con su dirección MAC (`92:71:b7:…`). Tiene una dirección IPv6 `fe80::…` que el kernel se pone solo (lo verás en el bloque 3), pero **ninguna IPv4**: nadie se la ha dado.

`exit` sale del equipo y vuelves a tu terminal. El equipo sigue encendido.

> 🐚 **Shell · `-br` y la ayuda de `ip`:** `-br` (*brief*) resume la salida en una línea por interfaz; sin él, `ip addr` da todos los detalles. Todos los subcomandos tienen ayuda: `ip addr help`, `ip route help`. Se pueden abreviar: `ip a`, `ip r`, `ip l` son `ip addr`, `ip route` e `ip link`.

### Paso 6 — El atajo para crear equipos

El comando del paso 4 es largo. A partir de ahora usarás [`scripts/equipo.sh`](../../scripts/equipo.sh), que ejecuta **exactamente** ese comando y te lo enseña:

```console
$ bash scripts/equipo.sh pc2 rl-lan
+ podman run -d --name rl-pc2 --hostname pc2 --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-lan:interface_name=eth0 localhost/rl-net:1
✔ equipo pc2 listo. Entra con:  podman exec -it rl-pc2 sh
```

Para un equipo con varias redes (un router), le dices también el nombre de cada interfaz: `bash scripts/equipo.sh router rl-lan:lan rl-dmz:dmz`. Y para las redes, el atajo es `bash scripts/red.sh rl-NOMBRE`.

### Paso 7 — Ejecuta comandos sin entrar

No hace falta entrar para un comando suelto: `podman exec EQUIPO comando`. Es lo que usan los `check.sh`.

```console
$ podman exec rl-pc2 ip -br link
lo               UNKNOWN        00:00:00:00:00:00 <LOOPBACK,UP,LOWER_UP>
eth0@if5         UP             3e:de:e7:46:4b:d7 <BROADCAST,MULTICAST,UP,LOWER_UP>
```

Cada equipo tiene su propia MAC. Apunta mentalmente que empiezan distinto: en el ejercicio 03 las verás viajar.

### Paso 8 — Mira la topología

[`scripts/topologia.sh`](../../scripts/topologia.sh) te enseña de un vistazo qué equipos hay, sus interfaces e IPs, y qué hay enchufado en cada switch:

```console
$ bash scripts/topologia.sh
EQUIPO     INTERFAZ   ESTADO IPv4
pc1        eth0       UP
pc2        eth0       UP

RED        EQUIPOS
rl-lan     pc1 pc2
```

Dos equipos en el mismo switch y sin IPs: todavía no pueden hablarse. Eso lo arreglas en el ejercicio 03.

## Verifica

Deja encendidos `pc1` y `pc2` en `rl-lan`:

```console
$ bash exercises/00b-laboratorio/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Crea un tercer equipo, `pc3`, en `rl-lan` y compruébalo con `topologia.sh`.
2. ⭐⭐ Crea una red `rl-dmz` y un equipo `multi` enchufado a `rl-lan` **y** a `rl-dmz`, con las interfaces llamadas `lan` y `dmz`. ¿Cuántas interfaces tiene?
3. ⭐⭐ ¿Qué permisos (*capabilities*) tiene un equipo? Encuentra `NET_ADMIN` en la salida de `podman inspect`.
4. ⭐⭐⭐ Demuestra que los equipos no tienen salida a internet, lee el error y explica cuál de las opciones del paso 3 o del 4 es la responsable.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** El atajo del paso 6.
- **2.** Primero la red con el atajo de redes; después `equipo.sh` con dos argumentos `red:interfaz`.
- **3.** `podman inspect rl-pc1 | grep -i cap`.
- **4.** `podman exec rl-pc1 ping -c1 1.1.1.1`. Fíjate en la palabra clave del error.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `bash scripts/equipo.sh pc3 rl-lan`.
- **2.** `bash scripts/red.sh rl-dmz` y `bash scripts/equipo.sh multi rl-lan:lan rl-dmz:dmz`; después `podman exec rl-multi ip -br link`.
- **3.** `podman inspect -f '{{.EffectiveCaps}}' rl-pc1`.
- **4.** *Network unreachable*: el equipo no tiene **ninguna ruta** hacia esa dirección (ni siquiera una IPv4). Lo causa `--ipam-driver none`: sin IP ni ruta por defecto, no hay a dónde mandar el paquete. Y aunque se la pusieras, `--internal` no deja salir del switch.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ bash scripts/cleanup.sh -y
```

Borra todos los equipos y redes del taller (la imagen se queda: `--images` la borraría también). En el ejercicio 03 los vuelves a crear.

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `podman build -t localhost/rl-net:1 rl-net/` | Construir la imagen de los equipos (una vez) |
| `bash scripts/red.sh rl-NOMBRE` | Crear un switch |
| `bash scripts/equipo.sh NOMBRE RED[:IFAZ]…` | Crear un equipo enchufado a una o varias redes |
| `podman exec -it rl-NOMBRE sh` | Entrar en un equipo (`exit` para salir) |
| `podman exec rl-NOMBRE comando` | Ejecutar un comando en un equipo sin entrar |
| `bash scripts/topologia.sh` | Ver equipos, interfaces, IPs y redes |
| `bash scripts/cleanup.sh -y` | Borrar todos los equipos y redes del taller |
