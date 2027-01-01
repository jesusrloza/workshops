# 03 · Firewall perimetral por zonas

> **Objetivo:** convertir el router en un firewall perimetral. Dividirás la oficina en tres zonas (LAN, DMZ e internet), decidirás qué puede cruzar de cada una a cada otra y lo escribirás con `nftables` en la cadena `forward`. Al terminar, si alguien toma `srv`, no llega a la LAN, y desde internet solo se ve lo que publicas. Es el modelo mental de FortiGate: interfaces, zonas y una política por pareja.

![Firewall por zonas en el router: de la LAN a internet todo, de la LAN a la DMZ la web y el ping, de la DMZ a internet la web y el DNS, de internet a la DMZ solo lo publicado con DNAT; de la DMZ y de internet a la LAN, nada](../../docs/assets/diagrams/firewall-zonas.svg)

Sigues con la oficina del 02. `srv` ya tiene su firewall de host, pero el reto 1 del 01 dejó dos hallazgos sin resolver: **desde internet se llega a la LAN y a la DMZ** (con una ruta, como en el paso 3 del 01) y **la DMZ llega a la LAN**. El firewall de `srv` no puede arreglar ninguno de los dos: el primero no pasa por `srv`, y el segundo lo *inicia* `srv`. Hay que filtrar donde se cruzan las redes, en el router.

## Antes de empezar

```console
$ bash exercises/03-firewall-zonas/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 02` reconstruye la oficina con el firewall de `srv`.

## Pasos

### Paso 1 — Lo que cruza hoy el router

El router solo tiene el NAT de Redes Linux 07: ningún filtro.

```console
$ podman exec -it rl-router sh
router:/# nft list ruleset
table ip nat {
	chain postrouting {
		type nat hook postrouting priority srcnat; policy accept;
		oifname "wan" masquerade
	}

	chain prerouting {
		type nat hook prerouting priority dstnat; policy accept;
		iifname "wan" tcp dport 80 dnat to 10.10.2.10
	}
}
router:/# exit
```

Ponte en el peor caso: alguien ha tomado `srv`. Es el equipo más expuesto, el único publicado en internet. ¿Hasta dónde llega desde ahí?

```console
$ podman exec -it rl-srv sh
srv:/# ping -c1 -W1 10.10.1.10
PING 10.10.1.10 (10.10.1.10) 56(84) bytes of data.
64 bytes from 10.10.1.10: icmp_seq=1 ttl=63 time=0.146 ms

--- 10.10.1.10 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.146/0.146/0.146/0.000 ms
srv:/# nmap -n -sn -PE 10.10.1.0/24
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-09 00:06 +0000
Nmap scan report for 10.10.1.10
Host is up (0.000037s latency).
Nmap scan report for 10.10.1.20
Host is up (0.000048s latency).
Nmap scan report for 10.10.1.112
Host is up (0.000019s latency).
Nmap scan report for 10.10.1.254
Host is up (0.000027s latency).
Nmap done: 256 IP addresses (4 hosts up) scanned in 1.97 seconds
srv:/# nmap -n -Pn -p 22,80,445 10.10.1.20
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-09 00:06 +0000
Nmap scan report for 10.10.1.20
Host is up (0.000073s latency).

PORT    STATE  SERVICE
22/tcp  closed ssh
80/tcp  closed http
445/tcp closed microsoft-ds

Nmap done: 1 IP address (1 host up) scanned in 0.08 seconds
srv:/# exit
```

Llega a toda la LAN, incluido `pc2`, que desde internet no se veía. Y cada puerto contesta `closed`: si en un PC hubiera una carpeta compartida (445) o un escritorio remoto, `srv` sería el trampolín perfecto. Este salto de un equipo tomado a los de al lado se llama **movimiento lateral** (*lateral movement* en MITRE ATT&CK), y es justo lo que una DMZ debe impedir.

La red tiene tres zonas, una por interfaz del router (las nombraste así en Redes Linux 07): `lan`, `dmz` y `wan`. Lo que se decide es qué puede **iniciar** conexiones de cada zona a cada otra. Las respuestas entran por la regla del estado, como en el 02:

| Origen ↓ · Destino → | LAN | DMZ | Internet |
|---|---|---|---|
| **LAN** | — | Web (80, 443) y ping | Todo |
| **DMZ** | **Nada** | — | Web (80, 443) y DNS: actualizaciones |
| **Internet** | **Nada** | Solo lo publicado con DNAT | — |

La lógica: cuanto más confías en una zona, más puede iniciar. La LAN (tu gente) puede casi todo. La DMZ (servidores expuestos, los primeros en caer) solo lo que necesita. Internet, solo lo que publicas. Y **nadie de fuera de la LAN inicia nada hacia ella**.

### Paso 2 — La cadena forward

En el 02, la cadena se enganchaba a `input`: lo dirigido a `srv`. Lo que **atraviesa** el router pasa por otro punto, `forward`. Crea la tabla y la cadena, de momento con política `accept` para no cortar nada mientras escribes:

```console
$ podman exec -it rl-router sh
router:/# nft add table inet filtro
router:/# nft add chain inet filtro reenvio '{ type filter hook forward priority filter; policy accept; }'
router:/# nft add rule inet filtro reenvio ct state established,related accept
router:/# nft add rule inet filtro reenvio ct state invalid drop
```

Las dos primeras reglas son las del 02, por las mismas razones. Aquí la del estado es todavía más importante: con ella, la tabla del paso 1 solo tiene que hablar de quién **empieza**. Sin ella, cada permiso necesitaría su regla de vuelta (DMZ → LAN para las respuestas de la web), y esa regla de vuelta sería justo el agujero que quieres cerrar. También deja pasar, como `related`, los errores ICMP que PMTUD necesita hacia la DMZ con MTU 1400 (Redes Linux 05).

La tabla de NAT es otra (`ip nat`) y no se toca: el filtro y el NAT conviven, cada uno en su punto del recorrido.

### Paso 3 — La matriz de zonas

Cada casilla de la tabla es una pareja *interfaz de entrada · interfaz de salida*. `nftables` puede buscar esa pareja en un **mapa** y saltar a lo que diga: aceptar, o una cadena con las reglas de esa casilla. Primero, las cadenas de las casillas que tienen condiciones:

```console
router:/# nft add chain inet filtro lan_dmz
router:/# nft add rule inet filtro lan_dmz icmp type echo-request accept
router:/# nft add rule inet filtro lan_dmz tcp dport '{ 80, 443 }' accept
router:/# nft add chain inet filtro dmz_wan
router:/# nft add rule inet filtro dmz_wan tcp dport '{ 80, 443 }' accept
router:/# nft add rule inet filtro dmz_wan udp dport 53 accept
router:/# nft add chain inet filtro wan_dmz
router:/# nft add rule inet filtro wan_dmz ct status dnat accept
```

`ct status dnat` es la clave de la casilla internet → DMZ: acepta solo las conexiones que el router ya ha traducido con su DNAT. No dice qué puerto ni qué equipo: lo que publique la tabla de NAT, y nada más. Desde internet, `10.10.2.10` directamente no pasa.

Ahora el mapa y la regla que lo consulta:

```console
router:/# nft add map inet filtro zonas '{ type ifname . ifname : verdict; }'
router:/# nft add element inet filtro zonas '{ "lan" . "wan" : accept, "lan" . "dmz" : jump lan_dmz, "dmz" . "wan" : jump dmz_wan, "wan" . "dmz" : jump wan_dmz }'
router:/# nft add rule inet filtro reenvio iifname . oifname vmap @zonas
router:/# nft list map inet filtro zonas
table inet filtro {
	map zonas {
		type ifname . ifname : verdict
		elements = { "lan" . "wan" : accept,
			     "dmz" . "wan" : jump dmz_wan,
			     "lan" . "dmz" : jump lan_dmz,
			     "wan" . "dmz" : jump wan_dmz }
	}
}
```

- **`type ifname . ifname : verdict`**: la clave son dos nombres de interfaz unidos (`.` concatena) y el valor, un veredicto.
- **`iifname . oifname vmap @zonas`**: para cada paquete nuevo, busca *entrada . salida* en el mapa y aplica lo que encuentre. Una sola búsqueda, por muchas zonas que haya.
- **`jump`**: salta a la cadena. Si ninguna regla de esa cadena decide, el paquete **vuelve** a `reenvio` y sigue por la siguiente regla.
- **Lo que no está en el mapa** (`dmz . lan`, `wan . lan`) no hace nada aquí y sigue hacia abajo. Igual que lo que vuelve de una cadena sin aceptar.

> **Del laboratorio a FortiGate.** Un FortiGate se configura exactamente así, con otros nombres:
>
> | FortiGate | Aquí |
> |---|---|
> | Interfaz (`port1`) o zona (varias interfaces juntas) | Interfaz del router: `lan`, `dmz`, `wan` |
> | Política de firewall: interfaz de entrada, de salida, origen, destino, servicio y acción | Un elemento del mapa `zonas` y su cadena |
> | Política implícita *deny* al final, con «Log violation traffic» | `policy drop` y la regla `log` (paso 4) |
> | Tabla de sesiones (`diagnose sys session list`) | conntrack: `ct state` |
> | IP virtual (VIP), y la política hacia ella | DNAT en `ip nat prerouting`, y `ct status dnat` (lo verás bien en el 04) |
> | *Local-in policy*: lo dirigido al propio FortiGate | La cadena `input` del router (reto 4) |
>
> En FortiGate tampoco hay tráfico entre interfaces sin una política que lo permita: lo que no está en la tabla, no pasa.

### Paso 4 — Apuntar y cerrar

Como en el 02: una regla de log para lo que llega al final sin aceptarse y, después, la política `drop`.

```console
router:/# nft add rule inet filtro reenvio log prefix '"fw-descarta "' group 1
router:/# nft chain inet filtro reenvio '{ policy drop; }'
router:/# nft list chain inet filtro reenvio
table inet filtro {
	chain reenvio {
		type filter hook forward priority filter; policy drop;
		ct state established,related accept
		ct state invalid drop
		iifname . oifname vmap @zonas
		log prefix "fw-descarta " group 1
	}
}
router:/# exit
```

Cuatro reglas para toda la oficina. La política vive en el mapa y en sus cadenas: para abrir o cerrar una casilla, cambias un elemento, no la cadena principal.

### Paso 5 — Probar la matriz

Primero, lo que debe seguir funcionando (LAN → DMZ, LAN → internet, internet → DMZ por DNAT y DMZ → internet):

```console
$ podman exec rl-pc1 curl -s http://10.10.2.10/
Hola desde srv
$ podman exec rl-pc1 curl -s http://198.51.100.80/
Bienvenido a internet
$ podman exec rl-web curl -s http://198.51.100.2/
Hola desde srv
$ podman exec rl-srv curl -s http://198.51.100.80/
Bienvenido a internet
```

Ahora, el equipo tomado. Repite lo del paso 1 desde `srv`:

```console
$ podman exec -it rl-srv sh
srv:/# ping -c1 -W1 10.10.1.10
PING 10.10.1.10 (10.10.1.10) 56(84) bytes of data.

--- 10.10.1.10 ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms

srv:/# nmap -n -Pn -p 22,80,445 10.10.1.20
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-09 00:07 +0000
Nmap scan report for 10.10.1.20
Host is up.

PORT    STATE    SERVICE
22/tcp  filtered ssh
80/tcp  filtered http
445/tcp filtered microsoft-ds

Nmap done: 1 IP address (1 host up) scanned in 3.06 seconds
srv:/# exit
```

Silencio: de `closed` a `filtered`. Desde la DMZ, la LAN ha desaparecido. Y desde internet, con la ruta del 01:

```console
$ podman exec -it rl-atacante sh
atacante:/# ip route add 10.10.0.0/16 via 198.51.100.2
atacante:/# ping -c1 -W1 10.10.1.10
PING 10.10.1.10 (10.10.1.10) 56(84) bytes of data.

--- 10.10.1.10 ping statistics ---
1 packets transmitted, 0 received, 100% packet loss, time 0ms

atacante:/# curl -sS --max-time 3 http://10.10.2.10/
curl: (28) Connection timed out after 3002 milliseconds
atacante:/# nmap -n -sn -PE 10.10.1.10,20,254 10.10.2.10,254
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-09 00:08 +0000
Nmap scan report for 10.10.1.254
Host is up (0.000029s latency).
Nmap scan report for 10.10.2.254
Host is up (0.000013s latency).
Nmap done: 5 IP addresses (2 hosts up) scanned in 0.25 seconds
atacante:/# nmap -n -sn 10.10.1.70-79 | tail -1
Nmap done: 10 IP addresses (10 hosts up) scanned in 5.06 seconds
atacante:/# ip route del 10.10.0.0/16 via 198.51.100.2
atacante:/# exit
```

De los cinco equipos que el 01 vio con ping, quedan dos, y son el propio router (`.254`): lo dirigido al router no pasa por `forward`, sino por `input`, que sigue sin filtro (reto 4). `srv` ya no se alcanza por su IP privada, solo por la pública.

Pero la última línea: diez equipos inventados siguen «vivos». Es el DNAT mal hecho del 01: un ACK al puerto 80 de **cualquier** dirección se traduce a `srv`, y `ct status dnat` lo acepta, porque el router lo ha traducido. El firewall hace lo que le dice la tabla de NAT; si la tabla de NAT publica de más, el firewall también. Lo arreglarás en el 04.

### Paso 6 — Los intentos, en el log

Escucha el canal NFLOG 1 del router (6 paquetes y se para solo) mientras `srv`, en segundo plano y con 2 segundos de retraso, intenta llegar a `pc2`:

```console
$ podman exec -d rl-srv sh -c 'sleep 2; nmap -n -Pn -p 22,80,445 10.10.1.20'
a75aad1e8115b2a8d2994a010b87b1ca604d480fd76476755d552af33cb6f5d3
$ podman exec rl-router tcpdump -c 6 -U -ni nflog:1 -w /tmp/descartes.pcap
tcpdump: listening on nflog:1, link-type NFLOG (Linux netfilter log messages), snapshot length 262144 bytes
6 packets captured
6 packets received by filter
0 packets dropped by kernel
$ podman exec rl-router tshark -r /tmp/descartes.pcap -T fields -e nflog.prefix -e ip.src -e ip.dst -e tcp.dstport
fw-descarta 	10.10.2.10	10.10.1.20	445
fw-descarta 	10.10.2.10	10.10.1.20	80
fw-descarta 	10.10.2.10	10.10.1.20	22
fw-descarta 	10.10.2.10	10.10.1.20	22
fw-descarta 	10.10.2.10	10.10.1.20	80
fw-descarta 	10.10.2.10	10.10.1.20	445
```

Mira el origen: **`srv` intentando entrar en la LAN**. Desde internet, los descartes son ruido de fondo (todo el mundo escanea a todo el mundo). Pero un servidor de la DMZ no tiene ningún motivo para abrir conexiones hacia la LAN: una línea así es la señal de que algo va muy mal en `srv`. En el reto 2 le darás su propio prefijo, para que destaque.

### Paso 7 — Guardar las reglas

Igual que en el 02, pero en el router hay **dos** tablas: el filtro y el NAT. `nft list ruleset` guarda las dos, y `flush ruleset` borra las dos:

```console
$ podman exec -it rl-router sh
router:/# nft list ruleset > /etc/router.nft
router:/# nft flush ruleset
router:/# nft list ruleset
router:/# nft -f /etc/router.nft
router:/# nft list ruleset | grep -E 'table|hook'
table ip nat {
		type nat hook postrouting priority srcnat; policy accept;
		type nat hook prerouting priority dstnat; policy accept;
table inet filtro {
		type filter hook forward priority filter; policy drop;
router:/# exit
$ podman cp rl-router:/etc/router.nft exercises/03-firewall-zonas/router.nft
```

Mientras no había reglas, entre el `flush` y el `-f`, el router lo dejaba pasar todo y la web publicada no funcionaba. En un firewall de verdad, nunca se vacía en caliente: se carga un archivo que empieza borrando su propia tabla, y `nft -f` lo aplica todo de una vez (o nada, si tiene un error). Es lo que hace [`solution/router.nft`](solution/router.nft): solo toca la tabla `inet filtro` y se puede cargar varias veces.

## Verifica

```console
$ bash exercises/03-firewall-zonas/check.sh
```

Comprueba la cadena (política, orden, mapa y log), cada casilla de la matriz desde su zona, la captura del log y tu archivo de reglas.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Desde `srv` no funciona `ping 198.51.100.80`. Para diagnosticar es útil: permítelo, solo de la DMZ a internet.
2. ⭐⭐ Convierte el paso 6 en una alarma: que lo que va de la DMZ a la LAN se apunte con su propio prefijo (`ALERTA-dmz-a-lan`) y se descarte ahí mismo, sin llegar al log general.
3. ⭐⭐ Que la LAN solo pueda salir a internet por web (80 y 443) y ping. Comprueba que `pc1` sigue resolviendo `www.ejemplo.org`. ¿Por qué funciona el DNS, si no lo has permitido? ¿Qué deja de funcionar? Después, déjalo como estaba: el resto del taller cuenta con que la LAN sale a todo.
4. ⭐⭐⭐ La *local-in policy*: protege al propio router. Que desde internet y desde la DMZ no conteste a nada que no haya iniciado él, y que la LAN siga teniendo DHCP, DNS y ping. Comprueba que el `nmap -sn -PE` del atacante en el paso 5 ya no ve ningún equipo.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Una regla más en la cadena de la casilla.
- **2.** Una casilla nueva en el mapa, con su cadena. `log` y `drop` pueden ir en la misma regla. Para cambiar el mapa: `nft add element`.
- **3.** La casilla `lan . wan` pasa de `accept` a una cadena. Un elemento que ya existe no se puede añadir otra vez. Para el DNS: ¿a quién le pregunta `pc1`, y quién sale a internet?
- **4.** Una cadena con `hook input` en el router, como la de `srv` en el 02. ¿Qué escucha el router (`ss -ulnp`)? Las reglas pueden mirar la interfaz de entrada: `iifname lan`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `nft add rule inet filtro dmz_wan icmp type echo-request accept`
- **2.** `nft add chain inet filtro dmz_lan`, `nft add rule inet filtro dmz_lan log prefix '"ALERTA-dmz-a-lan "' group 1 drop` y `nft add element inet filtro zonas '{ "dmz" . "lan" : jump dmz_lan }'`.
- **3.** Una cadena `lan_wan` con `icmp type echo-request accept` y `tcp dport { 80, 443 } accept`; `nft delete element inet filtro zonas '{ "lan" . "wan" }'` y luego `add element` con `jump lan_wan`. Prueba `dig @198.51.100.80`.
- **4.** `nft add chain inet filtro entrada '{ type filter hook input priority filter; policy accept; }'` con el estado, `lo`, ICMPv6, y `iifname lan` para el ping, `udp dport { 53, 67 }` y `tcp dport 53`; al final, `log` y `policy drop`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Nada que limpiar: el ejercicio 04 parte de esta oficina, con los dos firewalls puestos. Si la apagas o reinicias, `bash scripts/escenario.sh 03` la reconstruye (sin los retos).

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `nft add chain inet T C '{ type filter hook forward priority filter; policy accept; }'` | Cadena para lo que atraviesa el equipo |
| `nft add map inet T M '{ type ifname . ifname : verdict; }'` | Mapa de parejas de interfaces a veredictos |
| `nft add element inet T M '{ "a" . "b" : jump C }'` / `delete element … '{ "a" . "b" }'` | Añadir o quitar una casilla de la matriz |
| `nft add rule inet T C iifname . oifname vmap @M` | Decidir con el mapa según entrada y salida |
| `ct status dnat accept` | Aceptar solo lo que pasó por un DNAT |
| `nft list map inet T M` | Ver la matriz |
| `log prefix '"P "' group 1 drop` | Apuntar y descartar en una sola regla |
