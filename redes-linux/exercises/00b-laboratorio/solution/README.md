# Soluciones · 00b

**1.**
```console
$ bash scripts/equipo.sh pc3 rl-lan
$ bash scripts/topologia.sh
```

**2.**
```console
$ bash scripts/red.sh rl-dmz
$ bash scripts/equipo.sh multi rl-lan:lan rl-dmz:dmz
$ podman exec rl-multi ip -br link
lo               UNKNOWN        00:00:00:00:00:00 <LOOPBACK,UP,LOWER_UP>
dmz@if7          UP             ce:f1:64:a2:31:89 <BROADCAST,MULTICAST,UP,LOWER_UP>
lan@if8          UP             36:ed:3c:0a:e4:08 <BROADCAST,MULTICAST,UP,LOWER_UP>
```
Tres: `lo` y una por cada red. Un equipo con interfaces en varias redes es el primer paso para un router (ejercicio 04).

**3.**
```console
$ podman inspect -f '{{.EffectiveCaps}}' rl-pc1
[CAP_CHOWN CAP_DAC_OVERRIDE CAP_FOWNER CAP_FSETID CAP_KILL CAP_NET_ADMIN CAP_NET_BIND_SERVICE CAP_NET_RAW CAP_SETFCAP CAP_SETGID CAP_SETPCAP CAP_SETUID CAP_SYS_CHROOT]
```
`CAP_NET_ADMIN` y `CAP_NET_RAW` son las que añadimos; el resto son las de cualquier contenedor de Podman.

**4.**
```console
$ podman exec rl-pc1 ping -c1 1.1.1.1
ping: connect: Network unreachable
```
*Network unreachable* lo da **tu propio equipo**, antes de enviar nada: no tiene ninguna ruta hacia `1.1.1.1` (no tiene ni IPv4). Es por `--ipam-driver none`. Y aunque tuviera IP y ruta, `--internal` hace que el switch no tenga salida: el paquete se perdería sin respuesta.
