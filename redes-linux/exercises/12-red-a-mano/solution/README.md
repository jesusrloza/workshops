# Soluciones · 12

Todo se hace dentro de la caja (`podman exec -it rl-caja sh`).

**1.**
```console
caja:/# ip netns add e
caja:/# ip link add pe type veth peer name eth0 netns e
caja:/# ip link set pe master br0 up
caja:/# bridge vlan add dev pe vid 10 pvid untagged
caja:/# bridge vlan del dev pe vid 1
caja:/# ns e ip link set eth0 up
caja:/# ns e ip addr add 10.0.10.5/24 dev eth0
caja:/# ns e ip route add default via 10.0.10.254
caja:/# ns e ping -c1 10.0.10.2 | grep ttl
64 bytes from 10.0.10.2: icmp_seq=1 ttl=64 time=0.140 ms
caja:/# ns e ping -c1 10.0.20.4 | grep ttl
64 bytes from 10.0.20.4: icmp_seq=1 ttl=63 time=0.207 ms
```
A `b`, con TTL 64: misma VLAN, directo por el switch. A `d`, con TTL 63: un salto por el router. Añadir un equipo a una VLAN es cosa del switch (el puerto) y del equipo (su IP); el router no se entera.

**2.**
```console
$ podman exec -d rl-caja tcpdump -U -eni pa -c 2 -w /tmp/pa.pcap icmp
$ podman exec -d rl-caja ns r tcpdump -U -eni eth0 -c 4 -w /tmp/r.pcap icmp
$ podman exec rl-caja ns a ping -c1 10.0.20.3 > /dev/null
$ podman exec rl-caja tcpdump -enr /tmp/pa.pcap
01:26:36.857562 ae:1c:f2:83:49:92 > ce:17:9c:59:71:2d, ethertype IPv4 (0x0800), length 98: 10.0.10.1 > 10.0.20.3: ICMP echo request, id 184, seq 1, length 64
01:26:36.857634 ce:17:9c:59:71:2d > ae:1c:f2:83:49:92, ethertype IPv4 (0x0800), length 98: 10.0.20.3 > 10.0.10.1: ICMP echo reply, id 184, seq 1, length 64
$ podman exec rl-caja tcpdump -enr /tmp/r.pcap
01:26:36.857581 ae:1c:f2:83:49:92 > ce:17:9c:59:71:2d, ethertype 802.1Q (0x8100), length 102: vlan 10, p 0, ethertype IPv4 (0x0800), 10.0.10.1 > 10.0.20.3: ICMP echo request, id 184, seq 1, length 64
01:26:36.857596 ce:17:9c:59:71:2d > c6:87:00:16:33:a9, ethertype 802.1Q (0x8100), length 102: vlan 20, p 0, ethertype IPv4 (0x0800), 10.0.10.1 > 10.0.20.3: ICMP echo request, id 184, seq 1, length 64
01:26:36.857626 c6:87:00:16:33:a9 > ce:17:9c:59:71:2d, ethertype 802.1Q (0x8100), length 102: vlan 20, p 0, ethertype IPv4 (0x0800), 10.0.20.3 > 10.0.10.1: ICMP echo reply, id 184, seq 1, length 64
01:26:36.857630 ce:17:9c:59:71:2d > ae:1c:f2:83:49:92, ethertype 802.1Q (0x8100), length 102: vlan 10, p 0, ethertype IPv4 (0x0800), 10.0.20.3 > 10.0.10.1: ICMP echo reply, id 184, seq 1, length 64
```
En `pa`, `ethertype IPv4` a secas y 98 bytes: sin etiqueta. Es un puerto de acceso, y `a` no sabe que existen las VLAN. En la `eth0` del router, `802.1Q`, `vlan 10` o `vlan 20` y 102 bytes: los 4 bytes de más son la etiqueta. En `pa` solo pasan las dos tramas de `a`; por el trunk, las cuatro.

**3.**
```console
caja:/# ns r nft add table inet vlans
caja:/# ns r nft add chain inet vlans forward '{ type filter hook forward priority filter; policy accept; }'
caja:/# ns r nft add rule inet vlans forward ct state established,related accept
caja:/# ns r nft add rule inet vlans forward iifname eth0.20 oifname eth0.10 drop
caja:/# ns a ping -c1 -W1 10.0.20.3 | grep -E "ttl|loss"
64 bytes from 10.0.20.3: icmp_seq=1 ttl=63 time=0.146 ms
1 packets transmitted, 1 received, 0% packet loss, time 0ms
caja:/# ns c ping -c1 -W1 10.0.10.1 | grep -E "ttl|loss"
1 packets transmitted, 0 received, 100% packet loss, time 0ms
caja:/# ns r nft delete table inet vlans
```
La primera regla deja pasar las respuestas de cualquier conexión ya abierta: la respuesta de `c` al ping de `a` entra por `eth0.20` y sale por `eth0.10`, pero pertenece a una conexión que abrió `a`. La segunda tira todo lo **nuevo** de administración hacia ventas. El router solo ve dos interfaces, `eth0.10` y `eth0.20`: filtrar entre VLAN es lo mismo que filtrar entre la LAN y la DMZ. La última línea borra el firewall, para que el `check.sh` y el resto de los retos sigan como estaban.

**4.**
```console
caja:/# ip link add br1 type bridge vlan_filtering 1
caja:/# ip link set br1 up
caja:/# ip link add t0 type veth peer name t1
caja:/# ip link set t0 master br0 up
caja:/# ip link set t1 master br1 up
caja:/# for t in t0 t1; do bridge vlan add dev $t vid 10; bridge vlan add dev $t vid 20; bridge vlan del dev $t vid 1; done
caja:/# ip netns add f
caja:/# ip link add pf type veth peer name eth0 netns f
caja:/# ip link set pf master br1 up
caja:/# bridge vlan add dev pf vid 20 pvid untagged
caja:/# bridge vlan del dev pf vid 1
caja:/# ns f ip link set eth0 up
caja:/# ns f ip addr add 10.0.20.6/24 dev eth0
caja:/# ns f ping -c1 10.0.20.4 | grep ttl
64 bytes from 10.0.20.4: icmp_seq=1 ttl=64 time=0.158 ms
caja:/# ns f ping -c1 -W1 10.0.10.1 2>&1 | tail -1
ping: connect: Network unreachable
```
TTL 64: `f` llega a `d` sin router, aunque estén en switches distintos. La VLAN 20 cruza de `br0` a `br1` por el trunk `t0`–`t1`, etiquetada. Así se extiende una VLAN por todo un edificio: un trunk entre cada par de switches. A ventas no llega porque `f` no tiene puerta de enlace; con `ns f ip route add default via 10.0.20.254`, llegaría por el router, que está en `br0`, al otro lado del trunk.
