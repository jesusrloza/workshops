# Soluciones · 13

El final del ejercicio es la red del 12 con la tabla [`switch.nft`](../switch.nft) cargada en el bridge de `rl-lan`. `bash scripts/escenario.sh 13` lo deja así.

**1.** La impresora con su propia IP y el router como puerta de enlace:

```console
$ bash scripts/equipo.sh impresora rl-lan
$ podman exec rl-impresora ip addr add 10.10.1.30/24 dev eth0
$ podman exec rl-impresora ip route add default via 10.10.1.254
$ podman exec rl-pc1 ping -c1 -W1 10.10.1.30 | grep received
1 packets transmitted, 1 received, 0% packet loss, time 0ms
$ podman exec rl-impresora ping -c1 -W1 10.10.2.10 | grep received
1 packets transmitted, 1 received, 0% packet loss, time 0ms
$ podman unshare --rootless-netns nft list table bridge rl_switch | grep -o "counter packets [0-9]*"
counter packets 0
counter packets 0
```

El switch no la molesta: solo vigila quién habla en nombre de 10.10.1.254 y quién ofrece DHCP. Una impresora en su sitio no hace ninguna de las dos cosas. (Los contadores salen a 0 porque se recargó la tabla; si vienes del paso 6, lo que cuenta es que no suban.) Al terminar, `podman rm -f rl-impresora`.

**2.** Con la MAC del router cambiada, el switch deja sin red a **toda** la LAN: descarta las respuestas ARP y las ofertas DHCP del router de verdad, porque ya no llevan la MAC que tiene apuntada.

```console
$ podman exec rl-router sh -c 'ip link set lan address 02:00:00:00:fe:01 && cat /sys/class/net/lan/address'
02:00:00:00:fe:01
$ podman exec rl-pc2 sh -c 'ip neigh flush dev eth0; ping -c1 -W1 10.10.2.10 | grep received'
1 packets transmitted, 0 received, 100% packet loss, time 0ms
$ podman exec rl-portatil sh -c 'udhcpc -i eth0 -f -q -n -t 2 -T 1 2>&1 | tail -1'
udhcpc: no lease, failing
```

El arreglo es recargar el switch con la MAC nueva, que es lo mismo que el paso 6. Como el archivo empieza borrando la tabla, se puede recargar tantas veces como haga falta:

```console
$ podman unshare --rootless-netns nft -D LAN=$BR -D ROUTER=$(podman exec rl-router cat /sys/class/net/lan/address) -f exercises/13-fallos-lan/switch.nft
$ podman exec rl-pc2 sh -c 'ip neigh flush dev eth0; ping -c1 -W1 10.10.2.10 | grep received'
1 packets transmitted, 1 received, 0% packet loss, time 0ms
$ podman exec rl-portatil sh -c 'udhcpc -i eth0 -f -q -n 2>&1 | tail -1'
udhcpc: lease of 10.10.1.133 obtained from 10.10.1.254, lease time 3600
```

Para devolverle la MAC: `ip link set lan address` con la del paso 1, y otra vez la carga del switch. Es el precio de cualquier lista blanca: hay que mantenerla. En un switch real, la inspección ARP no se escribe a mano: se apoya en la tabla del DHCP snooping (qué IP dio el servidor de confianza a qué MAC y en qué puerto), y a la puerta de enlace se le pone una entrada estática que se cambia junto con el router.

**3.** [`vigilante.sh`](vigilante.sh) cuenta las MAC distintas de `arping` y los servidores distintos de `nmap`:

```console
$ podman cp exercises/13-fallos-lan/solution/vigilante.sh rl-pc1:/root/vigilante.sh
$ podman unshare --rootless-netns nft delete table bridge rl_switch
$ bash exercises/13-fallos-lan/averias.sh
✔ dos equipos nuevos en la LAN. Algo ha dejado de funcionar: mira qué le pasa a pc1
$ podman exec rl-pc1 sh /root/vigilante.sh
AVISO: varias MAC contestan por 10.10.1.254: [B6:00:43:0F:7D:10] [EA:4D:4D:F3:9B:2B]
AVISO: varios servidores DHCP en la LAN: ServerIdentifier:10.10.1.254 ServerIdentifier:192.168.1.1
revisado: 2 MAC por la puerta de enlace, 2 servidor(es) DHCP
$ podman unshare --rootless-netns nft -D LAN=$BR -D ROUTER=$(podman exec rl-router cat /sys/class/net/lan/address) -f exercises/13-fallos-lan/switch.nft
$ podman exec rl-pc1 sh /root/vigilante.sh
revisado: 1 MAC por la puerta de enlace, 1 servidor(es) DHCP
```

Con el switch, el vigilante de `pc1` no ve nada porque el switch ya no deja pasar las respuestas falsas: desde un equipo de la LAN, la red parece sana. Los dos equipos siguen enchufados, y quien lo sabe es el switch, en sus contadores. Por eso se vigila en el propio switch: un switch real manda a un syslog o a un FortiAnalyzer cada trama que descarta por inspección ARP o por DHCP snooping. El vigilante de un equipo sirve para las redes donde el switch no filtra. Al terminar, `podman rm -f rl-impresora rl-wifi` y `podman exec rl-pc1 rm /root/vigilante.sh`.
