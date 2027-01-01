# Soluciones · 07

**1.**
```console
$ podman exec rl-pc2 ip route add default via 10.10.1.254
$ podman exec rl-pc2 curl -s http://198.51.100.80/
Bienvenido a internet
$ podman exec rl-pc2 ip route del default
```
El NAT está en el router, pero `pc2` no le manda nada: en el ejercicio 04 solo le pusiste una ruta hacia la DMZ (`10.10.2.0/24`), y para el resto de destinos no tiene ruta. El NAT no puede arreglar una ida que no existe. (Al terminar, quita la ruta por defecto: en el ejercicio 08 `pc2` volverá a ser el que no tiene salida.)

**2.**
```console
$ podman exec rl-router nft add rule ip nat prerouting iifname wan tcp dport 8080 dnat to 10.10.2.10:80
$ podman exec rl-web curl -s http://198.51.100.2:8080/
Hola desde srv
$ podman exec rl-router nft -a list chain ip nat prerouting
table ip nat {
	chain prerouting { # handle 3
		type nat hook prerouting priority dstnat; policy accept;
		iifname "wan" tcp dport 80 dnat to 10.10.2.10 # handle 4
		iifname "wan" tcp dport 8080 dnat to 10.10.2.10:80 # handle 5
	}
}
$ podman exec rl-router nft delete rule ip nat prerouting handle 5
```
Con `dnat to IP:PUERTO` se cambia también el puerto. Es lo que hace `podman run -p 8080:80`: el 8080 de fuera lleva al 80 de dentro. `-a` muestra el *handle* (número) de cada regla, que es lo que pide `delete rule`. Tus números pueden ser otros.

**3.**
```console
$ podman exec -d rl-srv tcpdump -U -ni eth0 -c 3 -w /tmp/dnat.pcap tcp port 80
$ podman exec rl-web curl -s http://198.51.100.2/
Hola desde srv
$ podman exec rl-srv tcpdump -nr /tmp/dnat.pcap -c 3
reading from file /tmp/dnat.pcap, link-type EN10MB (Ethernet), snapshot length 262144
00:42:17.141013 IP 198.51.100.80.49606 > 10.10.2.10.80: Flags [S], seq 3657678435, win 64240, options [mss 1460,sackOK,TS val 964410518 ecr 0,nop,wscale 10], length 0
00:42:17.141022 IP 10.10.2.10.80 > 198.51.100.80.49606: Flags [S.], seq 999784608, ack 3657678436, win 64704, options [mss 1360,sackOK,TS val 568015224 ecr 964410518,nop,wscale 10], length 0
00:42:17.141037 IP 198.51.100.80.49606 > 10.10.2.10.80: Flags [.], ack 1, win 63, options [nop,nop,TS val 964410518 ecr 568015224], length 0
```
`srv` ve la IP **real** del cliente, `198.51.100.80`: el DNAT solo cambió el destino. La respuesta va a `198.51.100.80`, una red que `srv` no conoce, así que sale por su ruta por defecto, que es el router. El router tiene la conexión en conntrack y, al reenviarla, deshace la traducción: cambia el origen `10.10.2.10` por `198.51.100.2`, que es a quien llamó `web`.

Que el servidor vea la IP real del cliente es lo que se quiere: los logs de la web y las reglas por IP funcionan. Si la respuesta no pasara por el mismo router (otra ruta de salida), conntrack no podría deshacer el cambio y `web` recibiría una respuesta de una IP a la que no llamó. Es el problema del **enrutamiento asimétrico** con NAT.

**4.**
```console
$ podman exec rl-router nft add table ip filtro
$ podman exec rl-router nft add chain ip filtro paso '{ type filter hook forward priority 0; }'
$ podman exec rl-router nft add rule ip filtro paso ct state established,related accept
$ podman exec rl-router nft add rule ip filtro paso iifname wan ct status dnat accept
$ podman exec rl-router nft add rule ip filtro paso iifname wan drop
$ podman exec rl-web ip route add 10.10.0.0/16 via 198.51.100.2
$ podman exec rl-web ping -c1 -W1 10.10.1.10
PING 10.10.1.10 (10.10.1.10) 56(84) bytes of data.

--- 10.10.1.10 ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms
$ podman exec rl-web nc -zv -w2 10.10.2.10 80
nc: connect to 10.10.2.10 port 80 (tcp) timed out: Operation in progress
$ podman exec rl-web curl -s http://198.51.100.2/
Hola desde srv
$ podman exec rl-pc1 curl -s http://198.51.100.80/
Bienvenido a internet
$ podman exec rl-web ip route del 10.10.0.0/16 via 198.51.100.2
$ podman exec rl-router nft list table ip filtro
table ip filtro {
	chain paso {
		type filter hook forward priority filter; policy accept;
		ct state established,related accept
		iifname "wan" ct status dnat accept
		iifname "wan" drop
	}
}
```
Las reglas se leen de arriba abajo, y la primera que encaja decide:

1. `ct state established,related accept`: lo que pertenece a una conexión ya conocida (las respuestas a lo que pidió la oficina) pasa.
2. `iifname wan ct status dnat accept`: lo que entra desde internet **y** pasó por un DNAT pasa. Solo lo publicado.
3. `iifname wan drop`: el resto de lo que entra desde internet, fuera.

Este es un **firewall con estado** (*stateful*): no mira cada paquete por separado, sino a qué conexión pertenece, gracias a conntrack. Así funcionan los firewalls de verdad, FortiGate incluido.

Quítalo antes de seguir, para que el resto del bloque empiece desde el mismo punto que la guía: `podman exec rl-router nft delete table ip filtro`.
