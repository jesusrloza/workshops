# Soluciones · 08

**1.**
```console
$ podman exec rl-pc3 ip addr flush dev eth0
$ podman exec rl-pc3 udhcpc -i eth0 -f -q -n
udhcpc: started, v1.37.0
udhcpc: broadcasting discover
udhcpc: broadcasting select for 10.10.1.109, server 10.10.1.254
udhcpc: lease of 10.10.1.109 obtained from 10.10.1.254, lease time 3600
```
La misma `10.10.1.109`. El servidor tiene el préstamo apuntado con la MAC de `pc3` y su identificador de cliente, y mientras no caduque se lo reserva. Esta vez tampoco tardó 3 segundos: no hace falta comprobar con ping una IP que ya era de este cliente. Un equipo que se reinicia suele recibir la misma IP, aunque sea dinámica.

**2.**
```console
$ podman exec rl-pc3 ip link show eth0
2: eth0@if56: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc noqueue state UP mode DEFAULT group default qlen 1000
    link/ether 36:9d:49:89:e4:1d brd ff:ff:ff:ff:ff:ff link-netnsid 0
$ podman exec rl-router sh -c 'echo dhcp-host=36:9d:49:89:e4:1d,10.10.1.50 >> /etc/dhcp.conf'
$ podman exec rl-router pkill dnsmasq
$ podman exec rl-router dnsmasq --conf-file=/etc/dhcp.conf
$ podman exec rl-pc3 ip addr flush dev eth0
$ podman exec rl-pc3 udhcpc -i eth0 -f -q -n
udhcpc: started, v1.37.0
udhcpc: broadcasting discover
udhcpc: broadcasting select for 10.10.1.50, server 10.10.1.254
udhcpc: lease of 10.10.1.50 obtained from 10.10.1.254, lease time 3600
$ podman exec rl-router sed -i '/^dhcp-host=/d' /etc/dhcp.conf
$ podman exec rl-router pkill dnsmasq
$ podman exec rl-router dnsmasq --conf-file=/etc/dhcp.conf
```
(Tu MAC será otra.) Una reserva da siempre la misma IP a un equipo, sin configurarlo a mano: se usa para impresoras, servidores pequeños o cámaras, y para poder escribir reglas de firewall por IP. La dirección reservada puede estar fuera del pool. Al quitar la reserva, el préstamo de la `.50` sigue vigente hasta que caduque, así que `pc3` puede conservarla.

**3.**
```console
$ podman exec rl-router sed -i 's/^dhcp-range=.*/dhcp-range=10.10.1.100,10.10.1.101,255.255.255.0,1h/' /etc/dhcp.conf
$ podman exec rl-router pkill dnsmasq
$ podman exec rl-router dnsmasq --conf-file=/etc/dhcp.conf
$ bash scripts/equipo.sh pc4 rl-lan
$ bash scripts/equipo.sh pc5 rl-lan
$ bash scripts/equipo.sh pc6 rl-lan
$ podman exec rl-pc4 udhcpc -i eth0 -f -q -n
udhcpc: started, v1.37.0
udhcpc: broadcasting discover
udhcpc: broadcasting discover
udhcpc: broadcasting select for 10.10.1.100, server 10.10.1.254
udhcpc: lease of 10.10.1.100 obtained from 10.10.1.254, lease time 3600
$ podman exec rl-pc5 udhcpc -i eth0 -f -q -n
udhcpc: started, v1.37.0
udhcpc: broadcasting discover
udhcpc: broadcasting discover
udhcpc: broadcasting select for 10.10.1.101, server 10.10.1.254
udhcpc: lease of 10.10.1.101 obtained from 10.10.1.254, lease time 3600
$ podman exec rl-pc6 udhcpc -i eth0 -f -q -n
udhcpc: started, v1.37.0
udhcpc: broadcasting discover
udhcpc: broadcasting discover
udhcpc: broadcasting discover
udhcpc: broadcasting discover
udhcpc: broadcasting discover
udhcpc failed to get a DHCP lease
udhcpc: no lease, failing
$ podman exec rl-router grep -m2 'no address available' /var/log/dnsmasq.log
Dec  8 00:49:45 dnsmasq-dhcp[62]: 3367169050 DHCPDISCOVER(lan) 9e:19:38:64:ca:95 no address available
Dec  8 00:49:48 dnsmasq-dhcp[62]: 3367169050 DHCPDISCOVER(lan) 9e:19:38:64:ca:95 no address available
$ podman rm -f rl-pc4 rl-pc5 rl-pc6
$ podman exec rl-router sed -i 's/^dhcp-range=.*/dhcp-range=10.10.1.100,10.10.1.150,255.255.255.0,1h/' /etc/dhcp.conf
$ podman exec rl-router pkill dnsmasq
$ podman exec rl-router dnsmasq --conf-file=/etc/dhcp.conf
```
Con el pool lleno, el servidor ignora al tercero y `pc6` se queda sin red. Ese es el ataque de **agotamiento de DHCP** (*DHCP starvation*): un atacante pide cientos de préstamos con MACs inventadas hasta vaciar el pool, y los equipos legítimos dejan de conectarse. Además prepara el terreno para el reto 4: con el servidor legítimo callado, solo contesta el falso. Las defensas están en los switches: limitar cuántas MACs puede usar cada puerto (*port security*) y *DHCP snooping*.

**4.**
```console
$ podman exec rl-pc2 dnsmasq --port=0 --interface=eth0 --bind-interfaces --no-ping --dhcp-range=10.10.1.200,10.10.1.210,1h --dhcp-option=option:router,10.10.1.20 --dhcp-option=option:dns-server,10.10.1.20 --dhcp-leasefile=/var/lib/misc/falso.leases
$ bash scripts/equipo.sh pc4 rl-lan
$ podman exec rl-pc4 udhcpc -i eth0 -f -q -n
udhcpc: started, v1.37.0
udhcpc: broadcasting discover
udhcpc: broadcasting select for 10.10.1.209, server 10.10.1.20
udhcpc: lease of 10.10.1.209 obtained from 10.10.1.20, lease time 3600
$ podman exec rl-pc4 ip route
default via 10.10.1.20 dev eth0 metric 202
10.10.1.0/24 dev eth0 proto kernel scope link src 10.10.1.209
$ podman exec rl-pc4 cat /etc/resolv.conf
nameserver 10.10.1.20
$ podman exec rl-pc2 pkill dnsmasq
$ podman rm -f rl-pc4
```
Gana el servidor falso: el cliente acepta la **primera** oferta que le llega, y el falso no espera los 3 segundos de comprobación del legítimo. Ahora `pc4` envía todo lo que sale de su red a `pc2`, y le pregunta a `pc2` cada nombre. Si `pc2` activa `ip_forward` y reenvía al router de verdad, `pc4` ni lo nota: es un ataque de **intermediario** (*man in the middle*) completo, sin tocar ningún cable, y además `pc2` puede contestar con IPs falsas a las consultas DNS de `pc4`.

La defensa es **DHCP snooping**, en los switches: solo los puertos marcados como de confianza (donde está el servidor de verdad) pueden enviar Offer y ACK. Es uno de los primeros ajustes que se revisan en una red de empresa.
