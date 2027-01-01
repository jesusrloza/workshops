# 04 · Publicar servicios con DNAT

> **Objetivo:** publicar en internet los servicios de la DMZ sin publicar nada más. Arreglarás la regla DNAT que el 01 pilló publicando de más, publicarás también el HTTPS, verás las dos caras de una conexión traducida y harás que la oficina pueda usar la IP pública desde dentro (*hairpin*). En FortiGate, esto es una IP virtual (VIP).

![DNAT en el router: lo que llega a 198.51.100.2 por el 80 o el 443 se traduce a srv (10.10.2.10) y la cadena reenvio lo acepta con ct status dnat; lo que va a cualquier otra dirección de la oficina no se traduce y se descarta](../../docs/assets/diagrams/dnat.svg)

Sigues con la oficina del 03. El firewall por zonas cerró la LAN y la DMZ, pero dejó un cabo suelto: desde internet, con una ruta, `nmap` sigue viendo equipos inventados. La culpa no es del filtro, sino de la regla DNAT de Redes Linux 07, que el filtro acepta con `ct status dnat`. **El firewall publica lo que publique el NAT**: si la regla de NAT abarca de más, el filtro también.

## Antes de empezar

```console
$ bash exercises/04-dnat/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 03` reconstruye la oficina con los dos firewalls.

## Pasos

### Paso 1 — El DNAT publica de más

Mira la regla con su número (`-a`, el *handle*):

```console
$ podman exec -it rl-router sh
router:/# nft -a list chain ip nat prerouting
table ip nat {
	chain prerouting { # handle 3
		type nat hook prerouting priority dstnat; policy accept;
		iifname "wan" tcp dport 80 dnat to 10.10.2.10 # handle 4
	}
}
router:/# exit
```

«Todo lo que entre por la `wan` hacia el puerto 80, a `srv`». No dice **hacia qué dirección**. Compruébalo como atacante, con la ruta del 01:

```console
$ podman exec -it rl-atacante sh
atacante:/# ip route add 10.10.0.0/16 via 198.51.100.2
atacante:/# nmap -n -sn 10.10.1.70-79 | tail -1
Nmap done: 10 IP addresses (10 hosts up) scanned in 5.04 seconds
atacante:/# nmap -n -Pn -p 80 10.10.1.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-09 00:26 +0000
Nmap scan report for 10.10.1.10
Host is up (0.000074s latency).

PORT   STATE SERVICE
80/tcp open  http

Nmap done: 1 IP address (1 host up) scanned in 0.06 seconds
atacante:/# curl -s http://10.10.1.77/
Hola desde srv
```

Desde fuera, `pc1` parece tener una web, y `10.10.1.77`, que no existe, también. Ninguna de las dos es real: el router traduce el puerto 80 de **cualquier** dirección a `srv`, y el filtro lo acepta porque viene traducido. La matriz del 03 dice que de internet a la LAN no pasa nada, y en el puerto 80 sí pasa: cualquier dirección de la oficina lleva a `srv`. Querías publicar una dirección y la regla publica un rango entero.

### Paso 2 — Arreglar la regla

Lo que se publica es una dirección concreta, la IP pública del router. Cambia la regla en su sitio con `replace` y su *handle*. Usa el número que te haya salido en el paso 1:

```console
atacante:/# exit
$ podman exec -it rl-router sh
router:/# nft replace rule ip nat prerouting handle 4 iifname wan ip daddr 198.51.100.2 tcp dport 80 dnat to 10.10.2.10
router:/# nft -a list chain ip nat prerouting
table ip nat {
	chain prerouting { # handle 3
		type nat hook prerouting priority dstnat; policy accept;
		iifname "wan" ip daddr 198.51.100.2 tcp dport 80 dnat to 10.10.2.10 # handle 4
	}
}
router:/# exit
```

Repite las pruebas del atacante:

```console
$ podman exec -it rl-atacante sh
atacante:/# nmap -n -sn 10.10.1.70-79 | tail -1
Nmap done: 10 IP addresses (0 hosts up) scanned in 9.05 seconds
atacante:/# nmap -n -Pn -p 80 10.10.1.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-09 00:26 +0000
Nmap scan report for 10.10.1.10
Host is up.

PORT   STATE    SERVICE
80/tcp filtered http

Nmap done: 1 IP address (1 host up) scanned in 2.05 seconds
atacante:/# curl -sS --max-time 3 http://10.10.1.77/
curl: (28) Connection timed out after 3002 milliseconds
atacante:/# curl -s http://198.51.100.2/
Hola desde srv
atacante:/# ip route del 10.10.0.0/16 via 198.51.100.2
atacante:/# exit
```

Ahora el paquete hacia `10.10.1.77` no se traduce: llega a la cadena `reenvio` como lo que es, internet → LAN, una pareja que no está en el mapa, y se descarta. El firewall del 03 ya cubre toda la LAN. Y la web publicada sigue funcionando, porque `198.51.100.2` sí encaja.

### Paso 3 — Publicar el HTTPS

`srv` también sirve HTTPS (Redes Linux 10), pero desde internet no se ve:

```console
$ podman exec rl-web curl -sS --max-time 3 -k https://198.51.100.2/
curl: (7) Failed to connect to 198.51.100.2 port 443 after 0 ms: Could not connect to server
$ podman exec -it rl-router sh
router:/# nft add rule ip nat prerouting iifname wan ip daddr 198.51.100.2 tcp dport 443 dnat to 10.10.2.10
router:/# exit
$ podman exec rl-web curl -sk https://198.51.100.2/
Hola desde srv
```

```anatomia
podman exec rl-web curl -sS --max-time 3 -k https://198.51.100.2/
podman exec rl-web → corre en `web`, un equipo de internet
-sS → sin barra de progreso, pero mostrando los errores
--max-time 3 → se rinde a los 3 segundos en vez de esperar
-k → no comprueba el certificado del servidor (es autofirmado y está a nombre de `www.oficina.lab`, no de esta IP)
https://198.51.100.2/ → la IP pública de la oficina, por HTTPS (puerto 443)
```

Sin la regla, el paquete al 443 iba al propio router, que no escucha en ese puerto y contesta con un RST («Could not connect»). Con ella, llega a `srv`. `-k` porque el certificado de `srv` es autofirmado y está a nombre de `www.oficina.lab`, no de una IP.

**No has tocado el filtro.** La casilla internet → DMZ del 03 acepta `ct status dnat`: todo lo que publique la tabla de NAT. Es cómodo, y es justo lo que hacía peligrosa la regla del paso 1. En el reto 2 lo cambiarás por una lista de servicios.

### Paso 4 — Una conexión, dos direcciones

`conntrack` guarda cada conexión con **dos** juegos de direcciones: cómo llegó (original) y cómo se espera la respuesta (reply). Míralo justo después del `curl` del paso anterior:

```console
$ podman exec -it rl-router sh
router:/# conntrack -L -p tcp --dport 443
tcp      6 119 TIME_WAIT src=198.51.100.80 dst=198.51.100.2 sport=60358 dport=443 src=10.10.2.10 dst=198.51.100.80 sport=443 dport=60358 [ASSURED] mark=0 use=1
conntrack v1.4.8 (conntrack-tools): 1 flow entries have been shown.
router:/# exit
```

- **Original:** `web` (`198.51.100.80`) habló con `198.51.100.2:443`. Es lo único que ve el cliente.
- **Respuesta:** se espera de `10.10.2.10:443` hacia `198.51.100.80`. Cuando llega, el router le cambia el origen por `198.51.100.2` antes de enviarla. Por eso basta una regla: la vuelta se deshace sola.

¿Y qué ve `srv`? Captura en `srv` el primer SYN al 80 mientras `web` pide la página:

```console
$ podman exec -d rl-web sh -c 'sleep 2; curl -s http://198.51.100.2/ >/dev/null'
125ede909e9368189927884960f5573d3f5c00a36286a32da5bfc4994cd1789d
$ podman exec rl-srv tcpdump -c 1 -ni eth0 'tcp dst port 80 and tcp[tcpflags] & tcp-syn != 0'
tcpdump: verbose output suppressed, use -v[v]... for full protocol decode
listening on eth0, link-type EN10MB (Ethernet), snapshot length 262144 bytes
00:27:04.498876 IP 198.51.100.80.32856 > 10.10.2.10.80: Flags [S], seq 3184852731, win 65480, options [mss 65480,sackOK,TS val 160312264 ecr 0,nop,wscale 10], length 0
1 packet captured
1 packet received by filter
0 packets dropped by kernel
```

```anatomia
podman exec rl-srv tcpdump -c 1 -ni eth0 'tcp dst port 80 and tcp[tcpflags] & tcp-syn != 0'
podman exec rl-srv tcpdump -c 1 -ni eth0 → captura 1 paquete en `eth0` sin resolver nombres (como en el 01)
tcp dst port 80 → solo TCP con puerto de destino 80
and → ambas condiciones a la vez
tcp[tcpflags] & tcp-syn != 0 → mira el byte de banderas TCP y deja pasar solo los que llevan SYN: el primer paquete de cada conexión
```

`srv` ve la **IP real del cliente**: el DNAT solo cambia el destino. Es una ventaja: los logs de `srv` dicen quién se conecta, y su firewall de host podría filtrar por origen. Pero tiene una condición: la respuesta tiene que volver **por el router**, que es quien sabe deshacer la traducción. Aquí funciona porque el router es la puerta de enlace de `srv`. Si `srv` tuviera otra salida a internet, respondería por ella desde `10.10.2.10`, y el cliente tiraría una respuesta que no esperaba.

### Paso 5 — La IP pública, desde dentro

Alguien de la oficina abre la web con la dirección pública, por ejemplo desde un enlace en un correo:

```console
$ podman exec rl-pc1 curl -sS http://198.51.100.2/
curl: (7) Failed to connect to 198.51.100.2 port 80 after 0 ms: Could not connect to server
$ podman exec rl-pc1 dig +short www.oficina.lab
srv.oficina.lab.
10.10.2.10
```

No funciona: la regla dice `iifname wan`, y el paquete de `pc1` entra por la `lan`. No se traduce, llega al router, y el router no tiene nada en el 80. Con el nombre sí funciona, porque el DNS de la oficina da la IP interna: es el **DNS dividido** de Redes Linux 09, la solución más limpia. Pero no siempre se controla qué dirección usan los programas, así que lo normal es que la IP pública funcione también desde dentro. Se llama **hairpin NAT**: el paquete sale de la LAN, da la vuelta en el router (la «horquilla») y entra en la DMZ.

La condición que importa es el destino, no la interfaz. Sustituye las dos reglas por una sin `iifname`, con un conjunto de puertos:

```console
$ podman exec -it rl-router sh
router:/# nft flush chain ip nat prerouting
router:/# nft add rule ip nat prerouting ip daddr 198.51.100.2 tcp dport '{ 80, 443 }' dnat to 10.10.2.10
router:/# nft list chain ip nat prerouting
table ip nat {
	chain prerouting {
		type nat hook prerouting priority dstnat; policy accept;
		ip daddr 198.51.100.2 tcp dport { 80, 443 } dnat to 10.10.2.10
	}
}
router:/# exit
$ podman exec rl-pc1 curl -s http://198.51.100.2/
Hola desde srv
$ podman exec rl-web curl -sk https://198.51.100.2/
Hola desde srv
```

Desde la LAN, la conexión traducida pasa por la casilla LAN → DMZ del 03, que ya aceptaba el 80 y el 443. ¿Qué ve `srv` ahora?

```console
$ podman exec -d rl-pc1 sh -c 'sleep 2; curl -s http://198.51.100.2/ >/dev/null'
b8eab5d3d40c988cf66dfa0055f2da253f3612ea434f78691446723d3bceddf4
$ podman exec rl-srv tcpdump -c 1 -ni eth0 'tcp dst port 80 and tcp[tcpflags] & tcp-syn != 0'
tcpdump: verbose output suppressed, use -v[v]... for full protocol decode
listening on eth0, link-type EN10MB (Ethernet), snapshot length 262144 bytes
00:27:13.584582 IP 10.10.1.10.47450 > 10.10.2.10.80: Flags [S], seq 1426423251, win 64240, options [mss 1460,sackOK,TS val 4064760010 ecr 0,nop,wscale 10], length 0
1 packet captured
1 packet received by filter
0 packets dropped by kernel
```

La IP de `pc1`, tal cual. La respuesta de `srv` va a `10.10.1.10` por su puerta de enlace, el router, que la reconoce y le pone `198.51.100.2` como origen. Funciona porque el cliente y el servidor están en **redes distintas**. Si `srv` estuviera en la misma LAN que `pc1`, le respondería directamente, sin pasar por el router, y `pc1` tiraría una respuesta de `10.10.2.10` cuando esperaba una de `198.51.100.2`. En ese caso, el router tendría que hacer también SNAT (cambiar el origen por su propia IP), y `srv` dejaría de ver quién se conecta.

> **Del laboratorio a FortiGate.** Lo que has hecho es una **IP virtual (VIP)**:
>
> | FortiGate | Aquí |
> |---|---|
> | VIP: IP externa `198.51.100.2`, IP mapeada `10.10.2.10` | `ip daddr 198.51.100.2 … dnat to 10.10.2.10` |
> | *Port forwarding* del VIP (puerto externo → interno) | `tcp dport 8080 dnat to 10.10.2.10:80` (reto 1) |
> | Política de `wan` a `dmz` con el VIP como destino | La casilla `wan . dmz` y `ct status dnat` |
> | Política de la LAN hacia el VIP, para el hairpin | La casilla `lan . dmz` (ya existía) |
> | VIP sin *port forwarding* (NAT estático 1:1) | Reto 4 |
> | `diagnose debug flow` para seguir un paquete | `nft monitor trace` (reto 3) |
>
> La diferencia de modelo: en FortiGate, la política se escribe contra el VIP (la dirección pública). En `nftables`, el filtro ve el paquete ya traducido, con la dirección privada, y por eso hace falta `ct status dnat` (o mirar `ct original ip daddr`) para saber que vino por la pública.

### Paso 6 — Guardar las reglas

```console
$ podman exec rl-router sh -c 'nft list ruleset > /etc/router.nft'
$ podman cp rl-router:/etc/router.nft exercises/04-dnat/router.nft
```

El archivo lleva las dos tablas: el filtro del 03 y el NAT corregido. La versión comentada del NAT, que se puede cargar sola, está en [`solution/nat.nft`](solution/nat.nft).

## Verifica

```console
$ bash exercises/04-dnat/check.sh
```

Comprueba que cada DNAT mira el destino, que desde internet no se llega a la LAN, que la web y el HTTPS están publicados, el hairpin desde la LAN, que el resto (NAT de salida y firewall del 03) sigue en pie, y tu archivo de reglas.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Publica la web de `srv` también en el puerto 8080 de la IP pública (traducción de puerto: 8080 fuera, 80 dentro). ¿Se puede usar el 8080 de `10.10.2.10` desde la LAN?
2. ⭐⭐ El HTTPS es solo para una empresa colaboradora, que se conecta desde `198.51.100.80` (`web`). Cambia la casilla internet → DMZ para que acepte el 80 de cualquiera y el 443 solo de esa IP. ¿Puede seguir usándolo la oficina?
3. ⭐⭐ Sigue un paquete por dentro del router: el SYN del atacante (`198.51.100.66`) al 443, después del reto 2. ¿Qué dirección de destino ve el NAT y cuál ve la cadena `reenvio`? ¿Qué regla lo descarta?
4. ⭐⭐⭐ NAT 1:1: dale a `srv` su propia IP pública, `198.51.100.3`. Que su web y su HTTPS se publiquen en ella, y que, cuando `srv` sale a internet, `web` vea esa IP y no la del router. Comprueba que la LAN sigue saliendo con `198.51.100.2`.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `dnat to` acepta `IP:PUERTO`.
- **2.** Es una decisión del filtro, no del NAT: la cadena `wan_dmz`. `nft flush chain` la vacía. Una regla puede llevar a la vez `ct status dnat`, `ip saddr` y `tcp dport`.
- **3.** `meta nftrace set 1` marca un paquete y `nft monitor trace` enseña cada cadena y regla por la que pasa. La marca se pone en una cadena que vea el paquete antes que nadie: `hook prerouting priority raw`.
- **4.** Tres piezas: la dirección en la interfaz `wan` del router (si no, nadie contesta al ARP por ella), un DNAT para la nueva IP y un `snat to` para lo que sale de `srv`. ¿Delante o detrás del `masquerade`?

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `nft add rule ip nat prerouting ip daddr 198.51.100.2 tcp dport 8080 dnat to 10.10.2.10:80`
- **2.** `nft add rule inet filtro wan_dmz ct status dnat tcp dport 80 accept` y `… ct status dnat ip saddr 198.51.100.80 tcp dport 443 accept`. El `dport` del filtro es el ya traducido.
- **3.** `nft add chain inet filtro traza '{ type filter hook prerouting priority raw; }'`, `nft add rule inet filtro traza ip saddr 198.51.100.66 tcp dport 443 tcp flags syn meta nftrace set 1`, y `timeout 4 nft monitor trace` mientras el atacante hace `curl`.
- **4.** `ip addr add 198.51.100.3/24 dev wan`; `nft add rule ip nat prerouting ip daddr 198.51.100.3 tcp dport '{ 80, 443 }' dnat to 10.10.2.10`; `nft insert rule ip nat postrouting ip saddr 10.10.2.10 oifname wan snat to 198.51.100.3` (`insert`: la primera regla de NAT que encaja es la que se aplica).

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Nada que limpiar: el ejercicio 05 parte de esta oficina. Si la apagas o reinicias, `bash scripts/escenario.sh 04` la reconstruye (sin los retos).

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `nft -a list chain ip nat prerouting` | Ver las reglas de DNAT con su *handle* |
| `nft replace rule ip nat prerouting handle N …` | Cambiar una regla en su sitio |
| `ip daddr IP tcp dport { 80, 443 } dnat to IP_INTERNA` | Publicar servicios de una IP concreta |
| `… dnat to IP:PUERTO` / `… snat to IP` | Traducir también el puerto / cambiar el origen de lo que sale |
| `conntrack -L -p tcp --dport N` | Ver las conexiones, con su dirección original y la de respuesta |
| `meta nftrace set 1` + `nft monitor trace` | Seguir un paquete por cada cadena y regla |
