# Soluciones · 01

**1.**
```console
$ podman exec rl-srv nmap -n -sn 10.10.1.0/24 | grep report
Nmap scan report for 10.10.1.10
Nmap scan report for 10.10.1.20
Nmap scan report for 10.10.1.136
Nmap scan report for 10.10.1.254
```
Desde la DMZ se ve toda la LAN, y no hace falta ninguna ruta especial: `srv` tiene la ruta por defecto hacia el router, y el router reenvía todo. Si alguien toma el servidor expuesto (el que más papeletas tiene), desde ahí llega a los PCs. Una DMZ que llega a la LAN no aísla nada: lo cerrarás en el 03 con un firewall por zonas.

**2.**
```console
$ podman exec -d rl-srv tcpdump -c 6 -U -ni eth0 -w /tmp/connect.pcap tcp port 80
$ podman exec rl-pc3 nmap -n -Pn -sT -p 80 10.10.2.10 | grep tcp
80/tcp open  http
$ podman exec rl-srv tcpdump -nr /tmp/connect.pcap
reading from file /tmp/connect.pcap, link-type EN10MB (Ethernet), snapshot length 262144
21:24:55.676207 IP 10.10.1.136.55872 > 10.10.2.10.80: Flags [S], seq 3245057744, win 64240, options [mss 1460,sackOK,TS val 2893034963 ecr 0,nop,wscale 10], length 0
21:24:55.676222 IP 10.10.2.10.80 > 10.10.1.136.55872: Flags [S.], seq 3401310920, ack 3245057745, win 64704, options [mss 1360,sackOK,TS val 2890033793 ecr 2893034963,nop,wscale 10], length 0
21:24:55.676237 IP 10.10.1.136.55872 > 10.10.2.10.80: Flags [.], ack 1, win 63, options [nop,nop,TS val 2893034963 ecr 2890033793], length 0
21:24:55.676258 IP 10.10.1.136.55872 > 10.10.2.10.80: Flags [R.], seq 1, ack 1, win 63, options [nop,nop,TS val 2893034963 ecr 2890033793], length 0
```
Aparece el tercer paso del saludo (`[.]`, el ACK): la conexión se abre de verdad y después se corta con un RST. Ahora el **servidor web** acepta la conexión, así que un servicio que registre las conexiones la apuntaría en su log. También cambia la huella: el SYN lleva las opciones normales del sistema (`win 64240`, `sackOK`, `TS`), como cualquier programa, en lugar del `win 1024` pelado del escaneo SYN.

**3.**
```console
$ podman exec rl-router nft -a list chain ip nat prerouting
table ip nat {
	chain prerouting { # handle 3
		type nat hook prerouting priority dstnat; policy accept;
		iifname "wan" tcp dport 80 dnat to 10.10.2.10 # handle 4
	}
}
$ podman exec rl-router nft replace rule ip nat prerouting handle 4 iifname wan ip daddr 198.51.100.2 tcp dport 80 dnat to 10.10.2.10
$ podman exec rl-atacante ip route add 10.10.0.0/16 via 198.51.100.2
$ podman exec rl-atacante nmap -n -sn 10.10.1.0/24 | tail -1
Nmap done: 256 IP addresses (3 hosts up) scanned in 3.58 seconds
$ podman exec rl-atacante ip route del 10.10.0.0/16 via 198.51.100.2
$ podman exec rl-atacante curl -s http://198.51.100.2/
Hola desde srv
```
Con `ip daddr 198.51.100.2`, el DNAT solo traduce lo que va a la IP pública. Quedan 3 equipos vivos: `pc1`, `pc3` y el router. La LAN sigue al alcance de internet, porque eso no lo arregla el NAT sino un firewall (ejercicio 03). Puedes dejar la regla así: el ejercicio 04 la rehace.

**4.**
```console
$ podman exec rl-router grep -i lease /etc/dhcp.conf
dhcp-leasefile=/var/lib/misc/dnsmasq.leases
$ podman exec rl-router cat /var/lib/misc/dnsmasq.leases
1796768252 52:b0:de:e5:40:3e 10.10.1.136 * 01:52:b0:de:e5:40:3e
```
Caduca en el segundo `1796768252` desde 1970 (`date -d @1796768252`), y la MAC de `pc3` es `52:b0:de:e5:40:3e` (el `*` es que no envió nombre). La defensa tiene información que el atacante tiene que adivinar: los préstamos de DHCP, las tablas ARP del router o el inventario. Un equipo que aparece en `nmap -sn` pero no en el inventario merece una pregunta.
