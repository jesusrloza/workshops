# 05 · conntrack, límites de tasa y logs

> **Objetivo:** mirar dentro de la memoria del firewall, la tabla de conexiones, y usarla para defenderte. Verás nacer y morir una conexión, contarás lo que descarta el firewall, impedirás que un escaneo inunde el log, frenarás a quien abre conexiones demasiado deprisa y echarás a un atacante que ya estaba dentro.

![La tabla de conexiones del router: lo que pertenece a una conexión conocida se acepta en la primera regla; solo lo nuevo baja hasta la lista de bloqueo, el límite por IP y la regla del log, que también tiene su propio límite](../../docs/assets/diagrams/conntrack.svg)

Sigues con la oficina del 04. Desde el 02, todas las cadenas empiezan igual: `ct state established,related accept`. Esa línea es la que hace que el firewall sea **con estado** (*stateful*): el router recuerda cada conexión que dejó pasar y acepta sus paquetes sin volver a mirar las reglas. Esa memoria es la tabla de **conntrack**. Es la que hace rápido al firewall, y también la que explica por qué bloquear a alguien no siempre lo echa.

## Antes de empezar

```console
$ bash exercises/05-conntrack/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 04` reconstruye la oficina con los firewalls y el NAT.

## Pasos

### Paso 1 — La tabla de conexiones

Genera un poco de tráfico desde la oficina y mira qué recuerda el router:

```console
$ podman exec rl-pc1 curl -s -o /dev/null http://198.51.100.80/
$ podman exec rl-pc1 ping -c 1 -q 198.51.100.80
PING 198.51.100.80 (198.51.100.80) 56(84) bytes of data.

--- 198.51.100.80 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.137/0.137/0.137/0.000 ms
$ podman exec -it rl-router sh
router:/# conntrack -L
icmp     1 29 src=10.10.1.10 dst=198.51.100.80 type=8 code=0 id=20160 src=198.51.100.80 dst=198.51.100.2 type=0 code=0 id=20160 mark=0 use=1
tcp      6 119 TIME_WAIT src=10.10.1.10 dst=198.51.100.80 sport=38148 dport=80 src=198.51.100.80 dst=198.51.100.2 sport=80 dport=38148 [ASSURED] mark=0 use=1
conntrack v1.4.8 (conntrack-tools): 2 flow entries have been shown.
```

Cada línea es una conexión (el kernel las llama *flows*):

- **Protocolo y temporizador:** `tcp 6 119`. El número de protocolo y los **segundos que le quedan** a la entrada si no pasa nada más. Cada paquete de la conexión lo recarga.
- **Estado TCP:** `TIME_WAIT`. La conexión ya se cerró, y el router la recuerda un rato por si llega algún paquete rezagado. El ping no tiene estado: dura 30 segundos desde la última respuesta.
- **Las dos direcciones:** la original (`pc1` → `web`) y la respuesta que espera (`web` → `198.51.100.2`, la IP del router, por el `masquerade`). Lo viste en el 04.
- **`[ASSURED]`:** ha visto tráfico en los dos sentidos. Si la tabla se llena, el kernel borra antes las que no lo tienen.

¿Cuánto cabe y cuánto dura?

```console
router:/# conntrack -C
2
router:/# sysctl net.netfilter.nf_conntrack_max net.netfilter.nf_conntrack_tcp_timeout_established
net.netfilter.nf_conntrack_max = 262144
net.netfilter.nf_conntrack_tcp_timeout_established = 432000
router:/# exit
```

Caben 262 144 conexiones, y una conexión TCP establecida **sin tráfico** se recuerda 432 000 segundos: **5 días**. La tabla es finita, así que también es un blanco: si un atacante la llena, las conexiones nuevas, también las legítimas, ya no caben. Por eso los equipos de red vigilan `conntrack -C`, y los firewalls comerciales usan temporizadores más cortos. FortiGate, por ejemplo, olvida una sesión inactiva a la hora (`session-ttl`, 3600 s, por defecto). En el reto 3 lo cambiarás aquí.

### Paso 2 — Una conexión, de principio a fin

`conntrack -E` enseña los **eventos**: cada vez que una entrada se crea, cambia o se borra. Pide la página de `web` desde `pc1` dentro de un segundo, y mira mientras tanto:

```console
$ podman exec -d rl-pc1 sh -c 'sleep 1; curl -s http://198.51.100.80/ >/dev/null'
650af70436aa961f234fac9122bb61087bc8a01cd4f894f6ceb85825bea199e6
$ podman exec rl-router timeout 4 conntrack -E -p tcp
    [NEW] tcp      6 120 SYN_SENT src=10.10.1.10 dst=198.51.100.80 sport=43298 dport=80 [UNREPLIED] src=198.51.100.80 dst=198.51.100.2 sport=80 dport=43298
 [UPDATE] tcp      6 60 SYN_RECV src=10.10.1.10 dst=198.51.100.80 sport=43298 dport=80 src=198.51.100.80 dst=198.51.100.2 sport=80 dport=43298
 [UPDATE] tcp      6 432000 ESTABLISHED src=10.10.1.10 dst=198.51.100.80 sport=43298 dport=80 src=198.51.100.80 dst=198.51.100.2 sport=80 dport=43298 [ASSURED]
 [UPDATE] tcp      6 120 FIN_WAIT src=10.10.1.10 dst=198.51.100.80 sport=43298 dport=80 src=198.51.100.80 dst=198.51.100.2 sport=80 dport=43298 [ASSURED]
 [UPDATE] tcp      6 30 LAST_ACK src=10.10.1.10 dst=198.51.100.80 sport=43298 dport=80 src=198.51.100.80 dst=198.51.100.2 sport=80 dport=43298 [ASSURED]
 [UPDATE] tcp      6 120 TIME_WAIT src=10.10.1.10 dst=198.51.100.80 sport=43298 dport=80 src=198.51.100.80 dst=198.51.100.2 sport=80 dport=43298 [ASSURED]
conntrack v1.4.8 (conntrack-tools): 6 flow events have been shown.
```

```anatomia
podman exec rl-router timeout 4 conntrack -E -p tcp
podman exec rl-router → corre en el router, que es quien lleva la tabla de conexiones
timeout 4 → corta el comando a los 4 segundos (si no, `conntrack -E` espera eventos para siempre)
conntrack -E → muestra los **eventos** de la tabla: entradas nuevas, cambios y borrados
-p tcp → solo conexiones TCP
```

Es el saludo de tres pasos y el cierre de TCP (Redes Linux 04) vistos desde el firewall:

| Evento | Paquete que lo provoca | Para nftables (`ct state`) |
|---|---|---|
| `NEW … SYN_SENT [UNREPLIED]` | El SYN de `pc1` | `new`: lo decide la matriz de zonas |
| `SYN_RECV` | El SYN-ACK de `web` | `established`: ya hubo respuesta |
| `ESTABLISHED [ASSURED]` | El ACK de `pc1` | `established` |
| `FIN_WAIT`, `LAST_ACK`, `TIME_WAIT` | El cierre | `established` |

Solo el **primer paquete** pasa por las reglas de verdad. Todos los demás encajan con `ct state established,related accept`, la primera regla. Por eso un firewall con estado aguanta tanto tráfico: la decisión se toma una vez por conexión, no una vez por paquete. Fíjate en el temporizador de cada estado: 120 s para un SYN sin respuesta y 5 días para una conexión establecida.

### Paso 3 — ¿Cuánto descarta el firewall?

En el 03 pusiste un `log` al final de `reenvio`. Antes de limitarlo, mide cuánto escribe. La palabra `counter` delante cuenta los paquetes que llegan a la regla. Cambia la regla en su sitio con su *handle*:

```console
$ podman exec -it rl-router sh
router:/# nft -a list chain inet filtro reenvio
table inet filtro {
	chain reenvio { # handle 1
		type filter hook forward priority filter; policy drop;
		ct state established,related accept # handle 6
		ct state invalid drop # handle 7
		iifname . oifname vmap @zonas # handle 8
		log prefix "fw-descarta " group 1 # handle 9
	}
}
router:/# nft replace rule inet filtro reenvio handle 9 counter log prefix '"fw-descarta "' group 1
router:/# exit
```

Usa el *handle* que te haya salido a ti. Ahora, el atacante con la ruta del 01 y un escaneo con prisa: `--min-rate 500` le pide a `nmap` al menos 500 sondas por segundo.

```console
$ podman exec -it rl-atacante sh
atacante:/# ip route add 10.10.0.0/16 via 198.51.100.2
atacante:/# nmap -n -Pn --min-rate 500 10.10.1.10
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-10 01:07 +0000
Nmap scan report for 10.10.1.10
Host is up.
All 1000 scanned ports on 10.10.1.10 are in ignored states.
Not shown: 1000 filtered tcp ports (no-response)

Nmap done: 1 IP address (1 host up) scanned in 5.07 seconds
atacante:/# exit
$ podman exec rl-router nft list chain inet filtro reenvio
table inet filtro {
	chain reenvio {
		type filter hook forward priority filter; policy drop;
		ct state established,related accept
		ct state invalid drop
		iifname . oifname vmap @zonas
		counter packets 2000 bytes 88000 log prefix "fw-descarta " group 1
	}
}
```

Un escaneo de 5 segundos son **2000 líneas** de log: 1000 puertos, cada uno dos veces, porque `nmap` repite lo que no contesta. Con varios atacantes a la vez, el log crece sin parar, llena el disco o la licencia del analizador de logs (FortiAnalyzer cobra por GB al día) y entierra lo importante. Inundar el log también es un ataque: es la manera de que nadie vea lo que viene detrás.

### Paso 4 — Limitar el log

`limit rate` deja pasar un número de paquetes por segundo y para el resto. Delante del `log`, decide qué se apunta. **No cambia qué se descarta:** la política `drop` de la cadena sigue descartándolo todo. Un `counter` a cada lado del límite enseña la diferencia:

```console
$ podman exec rl-router nft replace rule inet filtro reenvio handle 9 counter limit rate 10/second counter log prefix '"fw-descarta "' group 1
$ podman exec rl-atacante nmap -n -Pn --min-rate 500 10.10.1.10 | tail -1
Nmap done: 1 IP address (1 host up) scanned in 5.05 seconds
$ podman exec rl-router nft list chain inet filtro reenvio | grep log
		counter packets 2000 bytes 88000 limit rate 10/second burst 5 packets counter packets 45 bytes 1980 log prefix "fw-descarta " group 1
$ podman exec rl-atacante ip route del 10.10.0.0/16 via 198.51.100.2
```

```anatomia
podman exec rl-router nft replace rule inet filtro reenvio handle 9 counter limit rate 10/second counter log prefix '"fw-descarta "' group 1
podman exec rl-router → corre en el router
nft replace rule → sustituye una regla que ya existe, sin borrarla ni cambiar su orden
inet filtro reenvio → familia, tabla y cadena donde está la regla
handle 9 → el número de identificación de la regla a sustituir (sale de `nft -a list`)
counter → cuenta paquetes y bytes que llegan hasta aquí
limit rate 10/second → deja pasar solo 10 paquetes por segundo hacia la siguiente acción
log prefix '"fw-descarta "' → registra el paquete con ese texto delante, para reconocerlo luego
group 1 → lo manda al grupo NFLOG 1, el que lee `tcpdump -i nflog:1`
```

Los mismos 2000 descartes y **45 líneas** de log: 10 por segundo durante 4 segundos, más las 5 primeras de golpe (`burst 5 packets`, que nft pone por defecto). Es el algoritmo del **cubo de fichas** (*token bucket*): el cubo tiene 5 fichas, se rellena a 10 por segundo, y cada paquete que pasa gasta una. El primer `counter` sigue contando todo, así que no pierdes la cifra. Solo pierdes el detalle de cada paquete, que en un escaneo no aporta nada.

### Paso 5 — Un límite para cada IP

Ahora el problema no es el log sino el servicio: alguien de internet pide la web publicada una y otra vez. Puede ser alguien probando contraseñas, alguien copiando la web entera o alguien intentando tumbarla. Mira cómo responde ahora, con 15 peticiones seguidas (`000` significa «sin respuesta en un segundo»):

```console
$ podman exec rl-atacante sh -c 'for i in $(seq 15); do curl -s -o /dev/null -w "%{http_code} " --max-time 1 http://198.51.100.2/; done; echo'
200 200 200 200 200 200 200 200 200 200 200 200 200 200 200 
```

```anatomia
podman exec rl-atacante sh -c 'for i in $(seq 15); do curl -s -o /dev/null -w "%{http_code} " --max-time 1 http://198.51.100.2/; done; echo'
podman exec rl-atacante → corre en el atacante
sh -c → una shell que ejecuta el bucle entero dentro del contenedor
for i in $(seq 15); do → repite 15 veces (`seq 15` da los números del 1 al 15)
curl -s -o /dev/null → pide la página, sin barra de progreso y tirando el cuerpo
-w "%{http_code} " → al terminar imprime solo el código HTTP, seguido de un espacio
--max-time 1 → si no hay respuesta en 1 segundo, abandona
; done; echo → cierra el bucle y añade un salto de línea final
```

Un `limit rate` como el del paso 4 sería **un solo cubo para todo internet**: el atacante gastaría las fichas y los clientes legítimos se quedarían sin web. Lo que hace falta es **un cubo por IP de origen**. En nftables, eso es un conjunto **dinámico**: la regla añade la IP al conjunto la primera vez que la ve, y cada elemento lleva su propio límite. Va en `wan_dmz`, la casilla de lo que entra de internet a la DMZ, y solo para conexiones nuevas:

```console
$ podman exec -it rl-router sh
router:/# nft add set inet filtro ritmo '{ type ipv4_addr; flags dynamic; timeout 1m; }'
router:/# nft insert rule inet filtro wan_dmz ct state new add @ritmo '{ ip saddr limit rate over 2/second burst 5 packets }' counter drop
router:/# nft list chain inet filtro wan_dmz
table inet filtro {
	chain wan_dmz {
		ct state new add @ritmo { ip saddr limit rate over 2/second burst 5 packets } counter packets 0 bytes 0 drop
		ct status dnat accept
	}
}
router:/# exit
```

Se lee así: «para cada conexión nueva, busca la IP de origen en `ritmo` (y añádela si no está). **Si va por encima de** 2 por segundo, después de una ráfaga de 5, cuéntala y descártala». `insert` la pone la primera, delante del `accept`. `timeout 1m` borra del conjunto las IPs que llevan un minuto sin aparecer, para que no crezca sin fin. Repite la prueba, y pide la web también desde `web`, otra IP de internet:

```console
$ podman exec rl-atacante sh -c 'for i in $(seq 15); do curl -s -o /dev/null -w "%{http_code} " --max-time 1 http://198.51.100.2/; done; echo'
200 200 200 200 200 000 200 200 000 200 200 000 200 200 000 
$ podman exec rl-web curl -s http://198.51.100.2/
Hola desde srv
$ podman exec rl-router nft list set inet filtro ritmo
table inet filtro {
	set ritmo {
		type ipv4_addr
		size 65535
		flags dynamic,timeout
		timeout 1m
		elements = { 198.51.100.66 limit rate over 2/second burst 5 packets expires 55s694ms,
			     198.51.100.80 limit rate over 2/second burst 5 packets expires 59s909ms }
	}
}
```

Las 5 primeras pasan (la ráfaga), y después el atacante va a dos por segundo: cada vez que una petición se queda sin respuesta, `curl` espera su segundo y el cubo se rellena un poco. `web` no lo nota, porque tiene su propio cubo. Dos por segundo es poco para una web de verdad, y está puesto así para que se vea. En producción el límite se elige mirando el tráfico normal (los contadores del paso 3 sirven para eso).

### Paso 6 — Echar a un atacante que ya está dentro

Te avisan de que `198.51.100.66` está atacando la web. Lo normal es una **lista de bloqueo**: un conjunto con las IPs vetadas, donde cada una caduca sola (`flags timeout`), para no dejar vetos olvidados para siempre. Ponla en `wan_dmz`, la primera:

```console
$ podman exec -it rl-router sh
router:/# nft add set inet filtro bloqueados '{ type ipv4_addr; flags timeout; }'
router:/# nft insert rule inet filtro wan_dmz ip saddr @bloqueados drop
router:/# nft list chain inet filtro wan_dmz
table inet filtro {
	chain wan_dmz {
		ip saddr @bloqueados drop
		ct state new add @ritmo { ip saddr limit rate over 2/second burst 5 packets } counter packets 4 bytes 240 drop
		ct status dnat accept
	}
}
router:/# exit
```

El atacante, mientras tanto, tiene una conexión abierta con la web. La simula este `nc`: conecta ya, espera 8 segundos y entonces pide la página. Mientras espera, bloquea su IP durante 10 minutos:

```console
$ podman exec -d rl-atacante sh -c '(sleep 8; printf "GET / HTTP/1.0\r\n\r\n") | nc 198.51.100.2 80 > /tmp/respuesta'
5be1def6d09dfc3cf8958cdd03259b26aef625598dbebf153c4606a8b8637ba7
$ podman exec rl-router nft add element inet filtro bloqueados '{ 198.51.100.66 timeout 10m }'
$ podman exec rl-atacante curl -sS --max-time 2 http://198.51.100.2/
curl: (28) Connection timed out after 2002 milliseconds
$ sleep 8
$ podman exec rl-atacante cat /tmp/respuesta
HTTP/1.1 200 OK
Date: Thu, 10 Dec 2026 01:07:57 GMT
Connection: close
Content-type: text/html
Accept-Ranges: bytes
Last-Modified: Thu, 10 Dec 2026 01:05:15 GMT
ETag: "6b19facb-f"
Content-Length: 15

Hola desde srv
```

```anatomia
podman exec rl-router nft add element inet filtro bloqueados '{ 198.51.100.66 timeout 10m }'
podman exec rl-router → corre en el router
nft add element → añade un elemento a un *set* (una lista con nombre), no una regla
inet filtro bloqueados → familia, tabla y nombre del set
'{ → las llaves delimitan los elementos; van entre comillas para que la shell no las toque
198.51.100.66 → la IP que se bloquea
timeout 10m }' → la entrada se borra sola a los 10 minutos
```

```anatomia
podman exec -d rl-atacante sh -c '(sleep 8; printf "GET / HTTP/1.0\r\n\r\n") | nc 198.51.100.2 80 > /tmp/respuesta'
podman exec -d rl-atacante → en el atacante, en segundo plano
sh -c → shell para encadenar la tubería
(sleep 8; → el paréntesis agrupa: espera 8 segundos antes de enviar nada, para mantener abierta la conexión
printf "GET / HTTP/1.0\r\n\r\n" → escribe una petición HTTP a mano (línea de petición y línea en blanco)
| nc 198.51.100.2 80 → la tubería la entrega a `nc` (netcat), que abre la conexión TCP al puerto 80
> /tmp/respuesta → guarda lo que conteste el servidor
```

Las conexiones **nuevas** del atacante ya no pasan, pero la que tenía abierta ha seguido funcionando. Sus paquetes nunca llegan a `wan_dmz`: los acepta antes `ct state established,related accept`. Con una sesión de SSH o una descarga, el atacante seguiría trabajando **5 días** (el temporizador del paso 1) a pesar del bloqueo. Hay que borrar también su entrada de la tabla. Repite la prueba: quita el veto, deja que el atacante abra otra conexión y, mientras espera, vétalo otra vez y borra su entrada:

```console
$ podman exec rl-router nft delete element inet filtro bloqueados '{ 198.51.100.66 }'
$ podman exec -d rl-atacante sh -c '(sleep 8; printf "GET / HTTP/1.0\r\n\r\n") | nc -w 5 198.51.100.2 80 > /tmp/respuesta'
055471eba1307793243ccafa6e28f1cb21e767bc531c512783375dc9a34dbdbe
$ podman exec -it rl-router sh
router:/# nft add element inet filtro bloqueados '{ 198.51.100.66 timeout 10m }'
router:/# conntrack -L -p tcp --state ESTABLISHED -s 198.51.100.66
tcp      6 431999 ESTABLISHED src=198.51.100.66 dst=198.51.100.2 sport=52974 dport=80 src=10.10.2.10 dst=198.51.100.66 sport=80 dport=52974 [ASSURED] mark=0 use=1
conntrack v1.4.8 (conntrack-tools): 1 flow entries have been shown.
router:/# conntrack -D -p tcp --state ESTABLISHED -s 198.51.100.66
tcp      6 431999 ESTABLISHED src=198.51.100.66 dst=198.51.100.2 sport=52974 dport=80 src=10.10.2.10 dst=198.51.100.66 sport=80 dport=52974 [ASSURED] mark=0 use=1
conntrack v1.4.8 (conntrack-tools): 1 flow entries have been deleted.
router:/# exit
$ sleep 14
$ podman exec rl-atacante cat /tmp/respuesta
```

Esta vez no llega nada. Borrada la entrada, el siguiente paquete del atacante ya no es parte de una conexión conocida: baja hasta `wan_dmz`, encaja con `@bloqueados` y se descarta. `nc -w 5` se cansa de esperar y se cierra. La regla general: **bloquear una IP tiene dos partes**, la regla y la limpieza de su estado. Termina quitando el veto, que el resto del taller usa el atacante:

```console
$ podman exec rl-router nft delete element inet filtro bloqueados '{ 198.51.100.66 }'
```

> **Del laboratorio a FortiGate.** La tabla de conntrack es la **tabla de sesiones** de FortiGate:
>
> | FortiGate | Aquí |
> |---|---|
> | `diagnose sys session list` (con `diagnose sys session filter src IP`) | `conntrack -L -s IP` |
> | `diagnose sys session clear` (con el mismo filtro) | `conntrack -D -s IP` |
> | `config system session-ttl` (3600 s por defecto) | `nf_conntrack_tcp_timeout_established` (reto 3) |
> | Política DoS: límite de sesiones nuevas o simultáneas por origen | El conjunto `ritmo` (paso 5) y `ct count` (reto 2) |
> | IPs en cuarentena, con caducidad | El conjunto `bloqueados` con `timeout` (reto 4: automático) |
> | Contadores de cada política y el log hacia FortiAnalyzer | `counter` y `log … group 1` con `limit rate` |
>
> Pasa lo mismo que aquí: cambiar una política en FortiGate no corta las sesiones ya abiertas. Para eso hay que borrarlas de la tabla.

### Paso 7 — Guardar las reglas

```console
$ podman exec rl-router sh -c 'nft list ruleset > /etc/router.nft'
$ podman cp rl-router:/etc/router.nft exercises/05-conntrack/router.nft
```

La versión comentada del filtro, que se puede cargar sola, está en [`solution/router.nft`](solution/router.nft).

## Verifica

```console
$ bash exercises/05-conntrack/check.sh
```

Comprueba el `counter` y el límite del log, que una ráfaga desde internet se frena y otra IP no lo nota, la lista de bloqueo, que el firewall del 03 sigue en pie y tu archivo de reglas.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Justo después de una ráfaga como la del paso 5, ¿qué IP tiene más entradas en la tabla del router? Saca una lista de IPs de origen con su número de entradas, de mayor a menor.
2. ⭐⭐ El límite del paso 5 frena el **ritmo**, pero no a quien abre pocas conexiones y las deja abiertas. Haz que ninguna IP de internet tenga más de 3 conexiones a la vez con la web publicada, y pruébalo con 4 `nc` abiertos a la vez.
3. ⭐⭐ Haz que el router olvide las conexiones TCP establecidas tras una hora sin tráfico, como FortiGate. ¿Cambia el temporizador de las conexiones que ya están en la tabla?
4. ⭐⭐⭐ Bloqueo automático: que quien supere el ritmo del paso 5 entre él solo en `@bloqueados` durante un minuto. ¿Qué ve el atacante en su ráfaga?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** La primera `src=` de cada línea de `conntrack -L` es el origen. `sort | uniq -c | sort -rn` cuenta repeticiones.
- **2.** `ct count over N` cuenta las conexiones que una clave tiene en la tabla. Va dentro de un conjunto dinámico, como el `limit` del paso 5.
- **3.** Es un `sysctl` del paso 1, y se puede cambiar dentro del contenedor del router (cada espacio de red tiene los suyos).
- **4.** Una regla puede añadir a más de un conjunto. Un elemento puede llevar su propio `timeout`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `conntrack -L 2>/dev/null | awk '{ for (i = 1; i <= NF; i++) if ($i ~ /^src=/) { print $i; break } }' | sort | uniq -c | sort -rn`.
- **2.** `nft add set inet filtro conexiones '{ type ipv4_addr; flags dynamic; }'` y `nft insert rule inet filtro wan_dmz ct state new add @conexiones '{ ip saddr ct count over 3 }' counter drop`. Para la prueba: `for i in 1 2 3 4; do podman exec -d rl-atacante sh -c 'sleep 6 | nc -w 3 198.51.100.2 80'; done`.
- **3.** `sysctl -w net.netfilter.nf_conntrack_tcp_timeout_established=3600`.
- **4.** Cambia la regla del ritmo por `… ct state new add @ritmo { ip saddr limit rate over 2/second burst 5 packets } add @bloqueados { ip saddr timeout 1m } counter drop`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Nada que limpiar: el ejercicio 06 parte de esta oficina. Si la apagas o reinicias, `bash scripts/escenario.sh 05` la reconstruye (sin los retos).

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `conntrack -L` / `conntrack -C` | Ver la tabla de conexiones / cuántas hay |
| `conntrack -E -p tcp` | Ver los eventos de la tabla en directo (con `timeout N`) |
| `conntrack -L -p tcp --state ESTABLISHED -s IP` | Filtrar por protocolo, estado y origen |
| `conntrack -D -s IP` | Borrar conexiones de la tabla (las corta) |
| `sysctl net.netfilter.nf_conntrack_max` | Tamaño de la tabla (y `…_tcp_timeout_established`, su temporizador) |
| `counter` | Contar los paquetes que llegan a ese punto de la regla |
| `limit rate 10/second` | Dejar pasar como mucho N paquetes por unidad de tiempo (cubo de fichas) |
| `add @SET { ip saddr limit rate over N/second } drop` | Un límite por IP de origen, en un conjunto dinámico |
| `add @SET { ip saddr ct count over N } drop` | Como mucho N conexiones a la vez por IP |
| `nft add element inet T SET '{ IP timeout 10m }'` | Vetar una IP durante un tiempo |
