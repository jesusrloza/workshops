# Redes Linux · exploración técnica

> Diciembre de 2026, en la máquina de desarrollo: Ubuntu, kernel 7.0, Podman 5.7.0 rootless, netavark, `kernel.apparmor_restrict_unprivileged_userns = 1`. **Pregunta:** ¿se puede montar el temario del [roadmap](../ROADMAP.md) entero sin `sudo`, con contenedores rootless como equipos de red?
>
> **Respuesta:** sí. Todo lo del temario funciona, con dos rodeos (`nsenter` en la «caja» y activar `autoconf` para SLAAC) que además sirven para enseñar.

## Decisiones que salen de la exploración

| Decisión | Por qué |
|---|---|
| **Imagen `localhost/rl-net:1`** (Alpine 3.22 + `iproute2`, `nftables`, `tcpdump`, `tshark`, `dnsmasq`, FRR, `iperf3`, `conntrack`, `bind-tools`, `busybox-extras`…) | 193 MB y 9 s de build. Con ella todo el taller funciona offline y no hace falta instalar nada en el host. Prefijo `rl-` y no `lab-`: así `cleanup.sh --images` del taller de Podman no la borra |
| **Redes = switches puros:** `podman network create --internal --disable-dns --ipam-driver none rl-…` | Sin `--ipam-driver none` Podman pone una IP `.1` en el bridge y asigna IPs él solo. Así el bridge no tiene IP (es un switch, no un router), nadie tiene IP hasta que se la pones, y no hay salida a internet ni DNS de Podman. Lo que aparece en la red, lo pone el alumno |
| **Equipos:** `podman run -d --name rl-X --hostname X --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --network rl-red:interface_name=lan localhost/rl-net:1` | `NET_ADMIN` permite configurar IPs, rutas y firewall; `NET_RAW`, hacer `ping` y `tcpdump`. `unmask=/proc/sys` permite `sysctl -w net.…` dentro del equipo (activar `ip_forward` a mano, como en un router real); los `sysctl` que no son de red siguen prohibidos (`kernel.hostname`: *Permission denied*) |
| **Interfaces con nombre:** `--network rl-lan:interface_name=lan` | El router tiene interfaces `lan`, `dmz` y `wan` en lugar de `eth0`, `eth1` y `eth2`: los diagramas y los comandos se leen solos |
| **Etiqueta `lab.workshop=redes-linux`** | `cleanup.sh` borra por etiqueta y por prefijo `rl-`, y no toca nada del taller de Podman |
| **Servidores web con `httpd` de busybox-extras** | Un servidor improvisado con `nc` no cierra la conexión y deja `curl` colgado hasta el timeout |

## Resultados

| # | Prueba | Resultado |
|---|---|---|
| 1 | Router entre dos redes `--internal` con `ip_forward`, rutas por defecto hacia él, `traceroute` | ✅ `traceroute` muestra el salto por el router. Sin ruta: `Network unreachable`, buen arranque para el ejercicio 04 |
| 1b | ¿Se cuela el tráfico por el gateway `.1` de Podman? | ✅ No: una red `--internal` no reenvía. Con `--ipam-driver none` el `.1` ni siquiera existe |
| 2 | NAT con nftables (`masquerade`) dentro del router, `conntrack -L` | ✅ El servidor ve la IP del router; `conntrack` muestra la traducción |
| 3 | `tcpdump` dentro de un equipo | ✅ Con `NET_RAW` |
| 3b | Capturar el bridge desde el host: `podman unshare --rootless-netns tcpdump -i podmanN` | ✅ Usa el `tcpdump` del host (opcional: `doctor.sh` lo marca como recomendado) |
| 4 | DHCP con `dnsmasq` y cliente `udhcpc` | ✅ DORA completo; el cliente recibe IP del pool y ruta por defecto |
| 5 | IPv6: RA de `dnsmasq`, SLAAC | ⚠️ Podman pone `autoconf=0` en `eth0`: llega la ruta por RA pero no se genera la dirección. Con `sysctl -w net.ipv6.conf.<if>.autoconf=1` (gracias a `unmask=/proc/sys`) o `--sysctl net.ipv6.conf.eth0.autoconf=1` funciona: buen momento para explicar qué es `autoconf` |
| 6 | OSPF con FRR entre dos routers (multicast por el bridge) | ✅ Adyacencia `Full` y rutas `proto ospf`. Con los timers por defecto tarda ~50 s (espera de 40 s para elegir el DR): en el ejercicio, `hello 2` / `dead 8` para que converja en segundos |
| 7 | «Caja» `--privileged` rootless: `ip netns add`, veth, bridge con `vlan_filtering`, 802.1Q, dummy, VXLAN, WireGuard | ✅ Todo se crea. ⚠️ `ip netns exec` e `ip -n` fallan (*mount of /sys failed*): el kernel no deja montar un `sysfs` nuevo desde el user namespace. **Rodeo:** `nsenter --net=/run/netns/X comando`, que no monta nada. El módulo 12 lo enseña así y explica que, con root, el comando habitual es `ip netns exec` |
| 8 | `tc qdisc … netem delay 100ms` | ✅ |
| 9 | AppArmor restringe los user namespaces sin privilegios (`unshare -r` falla) | ✅ No afecta a Podman, que tiene su perfil. Por eso el laboratorio se basa en Podman y no en `unshare` |
| 10 | Módulos del kernel (`8021q`, `wireguard`, `sch_netem`, `vxlan`, `dummy`) | ✅ Se cargan solos al usarlos desde el contenedor: no hace falta `sudo modprobe`. Si en otra distro no pasa, `doctor.sh` sugerirá el `modprobe` |

## Pendiente para Seguridad de redes

- WireGuard: la interfaz se crea; falta probar un túnel completo entre dos equipos.
- strongSwan (IPsec) y Suricata no están en la imagen: probarlos en su exploración.
- Al borrar contenedores aparece *rootless netns: kill network process: permission denied*. Es el mismo aviso inofensivo del troubleshooting de Podman.
