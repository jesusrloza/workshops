# 13 · Fallos en la LAN: IP duplicada y DHCP no autorizado

> **Objetivo:** diagnosticar y cortar los dos fallos de capa 2 más típicos de una oficina: un equipo con la IP de la puerta de enlace y un router wifi doméstico que reparte direcciones por DHCP. Los encuentras con `arping`, la tabla ARP y `nmap`, los frenas en cada equipo y en el switch (inspección ARP y DHCP snooping), y quitas la causa.

Sigues con la red del 12. Hasta aquí todo pasaba por el router y su firewall. Pero dentro de la LAN los equipos se encuentran entre ellos con dos protocolos que **se fían de cualquiera**:

- **ARP** traduce una IP a una MAC. Un equipo pregunta a todos «¿quién tiene 10.10.1.254?» y apunta la respuesta en su tabla. Nadie comprueba que quien contesta tenga derecho a esa IP.
- **DHCP** da la configuración de red a los equipos nuevos. El equipo grita «¿hay algún servidor DHCP?» y se queda con la **primera** oferta que llega, venga de quien venga.

Los dos fallos de este ejercicio no son ataques: son errores de los que pasan en cualquier oficina. Pero un atacante en la LAN aprovecha justo estas dos debilidades, y las defensas son las mismas.

## Antes de empezar

```console
$ bash exercises/13-fallos-lan/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 12` reconstruye la red (tarda un par de minutos: repite la captura del 12). El check previo comprueba también que puedes usar `nft` en el espacio de red de Podman: lo necesitas en el paso 6.

## Pasos

### Paso 1 — La LAN sana

Antes de romper nada, apunta cómo es la LAN cuando funciona. En `pc1`: la puerta de enlace, su MAC en la tabla ARP y quién contesta por ella:

```console
$ podman exec -it rl-pc1 sh
pc1:/# ip route
default via 10.10.1.254 dev eth0
10.10.1.0/24 dev eth0 proto kernel scope link src 10.10.1.10
pc1:/# ip neigh show 10.10.1.254
10.10.1.254 dev eth0 lladdr b6:00:43:0f:7d:10 REACHABLE
pc1:/# arping -c2 -I eth0 10.10.1.254
ARPING 10.10.1.254 from 10.10.1.10 eth0
Unicast reply from 10.10.1.254 [B6:00:43:0F:7D:10]  0.612ms
Unicast reply from 10.10.1.254 [B6:00:43:0F:7D:10]  0.606ms
Sent 2 probes (1 broadcast(s))
Received 2 response(s)
```

```anatomia
arping -c2 -I eth0 10.10.1.254
arping → pregunta por ARP quién tiene una IP, como `ping` pero en capa 2
-c2 → dos preguntas: la primera a todos (difusión) y la segunda a quien contestó
-I eth0 → por qué interfaz preguntar
10.10.1.254 → la IP por la que se pregunta: la puerta de enlace
```

Una sola MAC contesta, `b6:00:43:0f:7d:10`, la de la interfaz `lan` del router (la tuya será otra: Podman la genera al crear el equipo). Ahora, cuántos servidores DHCP hay. El script `broadcast-dhcp-discover` de `nmap` envía una petición DHCP y enseña **todas** las ofertas que llegan, sin quedarse con ninguna:

```console
pc1:/# nmap --script broadcast-dhcp-discover
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-17 15:54 +0000
Pre-scan script results:
| broadcast-dhcp-discover:
|   Response 1 of 1:
|     Interface: eth0
|     IP Offered: 10.10.1.141
|     DHCP Message Type: DHCPOFFER
|     Server Identifier: 10.10.1.254
|     IP Address Lease Time: 1h00m00s
|     Renewal Time Value: 30m00s
|     Rebinding Time Value: 52m30s
|     Subnet Mask: 255.255.255.0
|     Broadcast Address: 10.10.1.255
|     Domain Name Server: 10.10.1.254
|_    Router: 10.10.1.254
WARNING: No targets were specified, so 0 hosts scanned.
Nmap done: 0 IP addresses (0 hosts up) scanned in 10.16 seconds
pc1:/# exit
```

Un servidor, el router, con el reparto del ejercicio 08 de Redes Linux: direcciones de la 100 a la 150, por una hora, con 10.10.1.254 como puerta de enlace y DNS. El aviso del final es normal: no le has dado a `nmap` ningún equipo que escanear, solo el script.

Guarda la MAC buena en una variable de tu terminal, leída en el propio router: la usarás en los pasos 4 y 6.

```console
$ ROUTER=$(podman exec rl-router cat /sys/class/net/lan/address)
$ echo $ROUTER
b6:00:43:0f:7d:10
```

### Paso 2 — Dos equipos nuevos

Alguien conecta dos equipos a la LAN. No leas todavía lo que hace el script: averiguarlo es el ejercicio.

```console
$ bash exercises/13-fallos-lan/averias.sh
✔ dos equipos nuevos en la LAN. Algo ha dejado de funcionar: mira qué le pasa a pc1
$ podman exec rl-pc1 ping -c3 -W1 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.

--- 10.10.2.10 ping statistics ---
3 packets transmitted, 0 received, 100% packet loss, time 2036ms
$ podman exec rl-pc1 curl -s --max-time 3 https://www.oficina.lab/; echo $?
6
```

`pc1` no llega a `srv`, y `curl` sale con el código 6: ni siquiera resuelve el nombre. Las dos cosas pasan por 10.10.1.254, que es a la vez la puerta de enlace y el DNS. Si repites el `ping` puede que a ratos funcione: es la queja típica de «internet va y viene».

### Paso 3 — Diagnóstico: dos equipos con la misma IP

Lo primero, la tabla ARP de `pc1`, comparada con la del paso 1:

```console
$ podman exec rl-pc1 ip neigh show 10.10.1.254
10.10.1.254 dev eth0 lladdr ea:78:21:6a:f8:1a REACHABLE
$ podman exec rl-pc1 arping -c2 -I eth0 10.10.1.254
ARPING 10.10.1.254 from 10.10.1.10 eth0
Unicast reply from 10.10.1.254 [EA:78:21:6A:F8:1A]  0.888ms
Unicast reply from 10.10.1.254 [B6:00:43:0F:7D:10]  0.900ms
Unicast reply from 10.10.1.254 [B6:00:43:0F:7D:10]  0.601ms
Sent 2 probes (1 broadcast(s))
Received 3 response(s)
```

La puerta de enlace ha cambiado de MAC, y a la pregunta por difusión contestan **dos** equipos: el router (`B6:00:…`) y otro (`EA:78:…`). Es una **IP duplicada**: alguien ha configurado a mano un equipo con 10.10.1.254. `pc1` le manda a ese equipo todo lo que iba al router, y ese equipo no enruta nada.

¿Por qué `pc1` le ha hecho caso? Porque ARP no tiene autenticación. Cuando un equipo pregunta por difusión, su pregunta lleva su propia IP y su MAC, y Linux **actualiza** con ella la entrada que ya tenía para esa IP. Basta con que el equipo nuevo pregunte algo para que todos los que lo oyen cambien de MAC su puerta de enlace.

¿Dónde está enchufado? En una oficina se lo preguntas al switch: guarda en qué puerto ha visto cada MAC. Aquí el switch es el *bridge* de Podman que une `rl-lan`, y vive en el espacio de red de Podman (rootless), donde entras sin sudo con `podman unshare --rootless-netns`:

```console
$ BR=$(podman network inspect rl-lan --format '{{.NetworkInterface}}')
$ echo $BR
podman2
$ podman unshare --rootless-netns bridge fdb show br $BR | grep -v permanent
4a:db:c7:fe:41:b8 dev veth0 master podman2
b2:4c:5f:f1:38:f8 dev veth1 master podman2
b6:00:43:0f:7d:10 dev veth3 master podman2
62:5e:54:cb:0b:c6 dev veth7 master podman2
ea:78:21:6a:f8:1a dev veth12 master podman2
c6:d2:f5:c4:30:73 dev veth13 master podman2
```

```anatomia
podman unshare --rootless-netns bridge fdb show br $BR
podman unshare --rootless-netns → ejecuta el comando en el espacio de red de Podman, donde están los bridges de sus redes
bridge fdb show → la tabla de reenvío del switch (*forwarding database*): qué MAC ha visto en qué puerto
br $BR → solo la del bridge de rl-lan
```

`grep -v permanent` quita las MAC propias de cada puerto, que no interesan. La intrusa, `ea:78:21:6a:f8:1a`, está en el puerto `veth12`. Cada `veth` es el cable de un equipo; el nombre de tu bridge y los números de tus puertos serán otros. Hay además una MAC que no conocías en `veth13`. Ya llegarás a ella.

### Paso 4 — Defensa en el equipo: una entrada ARP fija

Lo más rápido para devolverle la red a `pc1` es decirle cuál es la MAC de su puerta de enlace y que no la cambie. Es la del router, que guardaste en `$ROUTER` en el paso 1 (si has abierto otra terminal, repite ese `ROUTER=`):

```console
$ podman exec rl-pc1 ip neigh replace 10.10.1.254 lladdr $ROUTER dev eth0 nud permanent
$ podman exec -it rl-pc1 sh
pc1:/# ip neigh show 10.10.1.254
10.10.1.254 dev eth0 lladdr b6:00:43:0f:7d:10 PERMANENT
pc1:/# ping -c2 -W1 10.10.2.10 | tail -2
2 packets transmitted, 2 received, 0% packet loss, time 1059ms
rtt min/avg/max/mdev = 0.139/0.190/0.242/0.051 ms
pc1:/# curl -s --max-time 3 https://www.oficina.lab/
Hola desde srv
pc1:/# exit
```

```anatomia
podman exec rl-pc1 ip neigh replace 10.10.1.254 lladdr $ROUTER dev eth0 nud permanent
ip neigh replace → crea la entrada de la tabla ARP de pc1, o la cambia si ya existe
lladdr $ROUTER → la MAC (*link-layer address*) de esa IP: la del router, `b6:00:43:0f:7d:10`
nud permanent → estado fijo: no caduca y ninguna respuesta ARP la cambia
```

`pc1` vuelve a funcionar. Pero mira `pc2`:

```console
$ podman exec rl-pc2 ip neigh show 10.10.1.254
10.10.1.254 dev eth0 lladdr ea:78:21:6a:f8:1a STALE
```

`pc2` sigue apuntando al intruso. Una entrada fija protege solo al equipo donde la pones. Habría que ponerla en cada equipo, rehacerla cuando se cambie el router y no sirve para los equipos que no controlas (móviles, impresoras). Es un buen apaño para un servidor crítico, no una defensa para toda la red.

### Paso 5 — El portátil nuevo no tiene red

Llega un portátil a la oficina y pide su dirección por DHCP. Para ver qué pasa, pídela cuatro veces seguidas; entre una y otra, `ip addr flush` la borra para empezar de cero:

```console
$ bash scripts/equipo.sh portatil rl-lan
+ podman run -d --name rl-portatil --hostname portatil --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-lan:interface_name=eth0 localhost/rl-sec:1
✔ equipo portatil listo. Entra con:  podman exec -it rl-portatil sh
$ podman exec rl-portatil sh -c 'for i in 1 2 3 4; do udhcpc -i eth0 -f -q -n 2>&1 | grep "lease of"; ip addr flush dev eth0; done'
udhcpc: lease of 192.168.1.157 obtained from 192.168.1.1, lease time 43200
udhcpc: lease of 192.168.1.157 obtained from 192.168.1.1, lease time 43200
udhcpc: lease of 10.10.1.133 obtained from 10.10.1.254, lease time 3600
udhcpc: lease of 192.168.1.157 obtained from 192.168.1.1, lease time 43200
```

Tres de cuatro veces, el portátil se queda con una dirección de `192.168.1.0/24`, una red que no existe en la oficina, dada por un servidor `192.168.1.1` que nadie ha montado. Con ella no llega a nada. Es una carrera: gana el servidor que contesta antes, y el router sale con desventaja porque, antes de ofrecer una dirección nueva, comprueba con un ping que nadie la esté usando. Tus resultados pueden salir en otro orden.

`nmap`, como en el paso 1, enseña a los dos:

```console
$ podman exec rl-pc1 nmap --script broadcast-dhcp-discover
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-17 15:55 +0000
Pre-scan script results:
| broadcast-dhcp-discover:
|   Response 1 of 2:
|     Interface: eth0
|     IP Offered: 192.168.1.149
|     DHCP Message Type: DHCPOFFER
|     Server Identifier: 192.168.1.1
|     IP Address Lease Time: 12h00m00s
|     Renewal Time Value: 6h00m00s
|     Rebinding Time Value: 10h30m00s
|     Subnet Mask: 255.255.255.0
|     Broadcast Address: 192.168.1.255
|     Domain Name Server: 192.168.1.1
|     Router: 192.168.1.1
|   Response 2 of 2:
|     Interface: eth0
|     IP Offered: 10.10.1.141
|     DHCP Message Type: DHCPOFFER
|     Server Identifier: 10.10.1.254
|     IP Address Lease Time: 1h00m00s
|     Renewal Time Value: 30m00s
|     Rebinding Time Value: 52m30s
|     Subnet Mask: 255.255.255.0
|     Broadcast Address: 10.10.1.255
|     Domain Name Server: 10.10.1.254
|_    Router: 10.10.1.254
Nmap done: 0 IP addresses (0 hosts up) scanned in 10.14 seconds
WARNING: No targets were specified, so 0 hosts scanned.
```

Un **servidor DHCP no autorizado**: `192.168.1.0/24`, préstamos de 12 horas y él mismo como puerta de enlace y DNS. Es el reparto de fábrica de un router wifi de casa, enchufado a la LAN por una boca que no es la de internet. Los equipos que ya tenían dirección siguen bien hasta que la renueven; los nuevos, a la suerte. Y con un servidor DHCP propio, quien lo controle decide la puerta de enlace y el DNS de los equipos que le hagan caso: es la forma más fácil de ponerse en medio.

### Paso 6 — Defensa en el switch

El sitio para cortar los dos fallos es el switch, que ve todas las tramas antes que los equipos. Los switches gestionables tienen dos funciones para esto:

- **Inspección ARP** (*Dynamic ARP Inspection*): descarta las respuestas ARP que asocian una IP con una MAC que no le corresponde.
- **DHCP snooping**: solo los puertos marcados como de confianza pueden enviar respuestas de servidor DHCP.

En el laboratorio, el switch es el bridge de Podman, y `nftables` tiene una familia `bridge` que filtra justo ahí. [`switch.nft`](switch.nft) hace las dos cosas para `rl-lan`:

```text
table bridge rl_switch {
  chain reenvio {
    type filter hook forward priority 0; policy accept;
    meta ibrname != $LAN accept                                    # las otras redes de Podman, sin tocar
    arp saddr ip 10.10.1.254 arp saddr ether != $ROUTER counter drop # inspección ARP
    udp sport 67 udp dport 68 ether saddr != $ROUTER counter drop    # DHCP snooping
  }
}
```

La cadena engancha en `forward`: las tramas que el switch pasa de un puerto a otro. Todo lo que no es de `rl-lan` sale sin tocar. En `rl-lan`, quien no sea el router no puede hablar en nombre de 10.10.1.254 ni contestar como servidor DHCP (del puerto 67 al 68). `$LAN` y `$ROUTER` son de tu máquina y se pasan al cargarla con las variables de los pasos 1 y 3 (si has abierto otra terminal, repite antes sus `ROUTER=` y `BR=`):

```console
$ echo $BR $ROUTER
podman2 b6:00:43:0f:7d:10
$ podman unshare --rootless-netns nft -D LAN=$BR -D ROUTER=$ROUTER -f exercises/13-fallos-lan/switch.nft
```

```anatomia
podman unshare --rootless-netns nft -D LAN=$BR -D ROUTER=$ROUTER -f exercises/13-fallos-lan/switch.nft
podman unshare --rootless-netns → en el espacio de red de Podman, donde está el bridge de rl-lan (sin sudo)
nft -D LAN=$BR → define `$LAN` para el archivo: el nombre del bridge
-D ROUTER=$ROUTER → define `$ROUTER`: la MAC de la interfaz lan del router
-f exercises/13-fallos-lan/switch.nft → carga el archivo (sustituye la tabla si ya existía)
```

Ahora prueba desde `pc2`, que seguía engañado, y desde el portátil:

```console
$ podman exec rl-pc2 sh -c 'ip neigh flush dev eth0; arping -c2 -I eth0 10.10.1.254; ping -c1 -W1 10.10.2.10 | grep received'
ARPING 10.10.1.254 from 10.10.1.20 eth0
Unicast reply from 10.10.1.254 [B6:00:43:0F:7D:10]  0.620ms
Unicast reply from 10.10.1.254 [B6:00:43:0F:7D:10]  0.596ms
Sent 2 probes (1 broadcast(s))
Received 2 response(s)
1 packets transmitted, 1 received, 0% packet loss, time 0ms
$ podman exec rl-portatil sh -c 'for i in 1 2 3 4; do udhcpc -i eth0 -f -q -n 2>&1 | grep "lease of"; ip addr flush dev eth0; done'
udhcpc: lease of 10.10.1.133 obtained from 10.10.1.254, lease time 3600
udhcpc: lease of 10.10.1.133 obtained from 10.10.1.254, lease time 3600
udhcpc: lease of 10.10.1.133 obtained from 10.10.1.254, lease time 3600
udhcpc: lease of 10.10.1.133 obtained from 10.10.1.254, lease time 3600
$ podman unshare --rootless-netns nft list table bridge rl_switch
table bridge rl_switch {
	chain reenvio {
		type filter hook forward priority 0; policy accept;
		meta ibrname != "podman2" accept
		arp saddr ip 10.10.1.254 arp saddr ether != b6:00:43:0f:7d:10 counter packets 2 bytes 56 drop
		udp sport 67 udp dport 68 ether saddr != b6:00:43:0f:7d:10 counter packets 28 bytes 9184 drop
	}
}
```

`pc2` solo oye al router, y el portátil recibe las cuatro veces la dirección buena. Los contadores son ahora tu alarma: cada paquete descartado es alguien que habla en nombre de otro. Las ofertas DHCP van a todos los puertos, y el contador suma una vez por cada puerto al que el switch se negó a copiarlas: 28 son 4 ofertas por 7 puertos.

La defensa del switch protege a **todos** los equipos de la LAN, también a los que no controlas, y sin tocar ninguno. Su precio es que el switch tiene que saber cuál es la MAC buena: si cambias el router, hay que actualizarlo (reto 2).

> **En FortiGate:** la LAN suele ir por un FortiSwitch gestionado desde el FortiGate (FortiLink). En la interfaz de la VLAN, `set switch-controller-dhcp-snooping enable` y `set switch-controller-arp-inspection enable`; en el FortiSwitch, solo el puerto que va al FortiGate queda como de confianza (`set dhcp-snooping trusted`).

### Paso 7 — Quitar la causa

Las defensas frenan el daño, pero la causa sigue enchufada. Con la tabla del switch del paso 3 vas a los dos puertos (`veth12` y `veth13`). Ahora sí, lee [`averias.sh`](averias.sh): una impresora con la IP de la puerta de enlace y un router wifi doméstico. Configurar bien la impresora es el reto 1; de momento, desenchufa los dos:

```console
$ podman rm -f rl-impresora rl-wifi
rl-impresora
rl-wifi
```

Y quita la entrada fija de `pc1`: con el switch ya no hace falta, y el día que cambies el router sería un problema más.

```console
$ podman exec rl-pc1 sh -c 'ip neigh del 10.10.1.254 dev eth0; ping -c1 -W1 10.10.2.10 | grep received; ip neigh show 10.10.1.254'
1 packets transmitted, 1 received, 0% packet loss, time 0ms
10.10.1.254 dev eth0 lladdr b6:00:43:0f:7d:10 REACHABLE
```

La tabla `rl_switch` se queda. Es lo que evita que el próximo error de este tipo vuelva a dejar sin red a la oficina.

## Verifica

```console
$ bash exercises/13-fallos-lan/check.sh
```

El check mira que el switch tenga la tabla `rl_switch` en el bridge de `rl-lan` con la MAC del router en las dos reglas, que la impresora y el wifi ya no estén, que `pc1` no tenga entradas fijas, que `nmap` vea un solo servidor DHCP (el router) y que `pc1` llegue a `srv`.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ **La impresora, bien.** Vuelve a enchufar la impresora con su propia IP, `10.10.1.30`, y el router como puerta de enlace. Comprueba que `pc1` llega a ella, que ella llega a `srv` y que los contadores del switch no se mueven.
2. ⭐⭐ **Cambiar el router.** Simula un router nuevo cambiándole la MAC a la interfaz `lan` (`ip link set lan address 02:00:00:00:fe:01`). ¿Qué le pasa a la LAN? ¿Cómo lo arreglas sin quitar el switch? Al terminar, devuélvele su MAC.
3. ⭐⭐⭐ **Un vigilante.** Escribe un script para `pc1` que avise si contesta más de una MAC por 10.10.1.254 o si hay más de un servidor DHCP. Pruébalo con `averias.sh` con el switch y sin él. ¿Por qué con el switch se queda callado aunque los dos equipos sigan enchufados? ¿Dónde vigilarías entonces?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `bash scripts/equipo.sh impresora rl-lan`, y después `ip addr add` y `ip route add default via`, como en Redes Linux. Los contadores, con `nft list table bridge rl_switch`.
- **2.** Después del cambio, `ip neigh flush` en `pc2` y un `udhcpc` desde el portátil. La solución está en el `-D ROUTER=` del paso 6.
- **3.** Las dos medidas son las de los pasos 3 y 5: cuenta las MAC distintas de `arping` y los `Server Identifier` distintos de `nmap`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Quita el portátil; lo demás se queda, porque el 14 sigue con esta red:

```console
$ podman rm -f rl-portatil
rl-portatil
```

`bash scripts/cleanup.sh` borra también la tabla del switch. Si el 14 te da problemas, `bash scripts/escenario.sh 12` vuelve a la red del 12, sin el switch.

## Resumen

| Pieza | Para qué |
|---|---|
| ARP | Traduce IP → MAC; cualquiera puede contestar y los equipos se lo creen |
| `arping -I eth0 IP` | Quién contesta por una IP; dos MAC distintas son una IP duplicada |
| `ip neigh replace … nud permanent` | Entrada ARP fija: protege solo a ese equipo |
| DHCP | El equipo nuevo se queda con la primera oferta que llega |
| `nmap --script broadcast-dhcp-discover` | Todos los servidores DHCP que contestan en la LAN |
| `bridge fdb show` | En qué puerto del switch está cada MAC |
| `podman unshare --rootless-netns` | Entrar en el espacio de red de Podman, donde están sus bridges |
| `table bridge` de nftables | Filtrar en el switch, entre puertos de la misma red |
| Inspección ARP | Solo el dueño de una IP puede contestar por ella |
| DHCP snooping | Solo los puertos de confianza pueden ofrecer DHCP |
