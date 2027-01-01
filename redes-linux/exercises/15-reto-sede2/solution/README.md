# Soluciones · 15

## El reto

[`sede2.sh`](sede2.sh) monta la sede 2 entera sobre `bash scripts/escenario.sh sede1`, en el orden del paso 3, y [`sede2.conf`](sede2.conf) es el `dnsmasq` de `router2` (DHCP y DNS en un solo proceso). Están comentados línea a línea. Para probarlos:

```console
$ bash scripts/escenario.sh sede1
$ bash exercises/15-reto-sede2/solution/sede2.sh
$ bash exercises/15-reto-sede2/check.sh
```

Lo que conviene mirar al comparar con tu solución:

- **OSPF:** la configuración de `router2` del ejercicio 13 sirve tal cual. `wan` no entra en OSPF porque 198.51.100.0/24 no está en ninguna línea `network`: la oficina no necesita saber nada de la línea de la sede 2.
- **NAT:** `oifname wan`. Si haces *masquerade* de todo lo que sale, el tráfico hacia la oficina también sale con la IP de `router2` y `srv` deja de ver quién le habla de verdad. Además, ya no podría filtrar por equipo.
- **DNS:** `local=/sede2.oficina.lab/` y `server=/oficina.lab/10.10.2.10` conviven porque gana el dominio más largo. `router2` llega a `srv` gracias a la ruta que aprendió por OSPF:

```console
$ podman exec rl-router2 ip route
10.10.1.0/24 nhid 21 via 10.99.1.1 dev enlace1 proto ospf metric 20 
10.10.2.0/24 nhid 21 via 10.99.1.1 dev enlace1 proto ospf metric 20 
10.20.1.0/24 dev sede2 proto kernel scope link src 10.20.1.254 
10.99.1.0/30 dev enlace1 proto kernel scope link src 10.99.1.2 
10.99.2.0/30 dev enlace2 proto kernel scope link src 10.99.2.2 
198.51.100.0/24 dev wan proto kernel scope link src 198.51.100.3 
$ podman exec rl-pc5 getent hosts www.oficina.lab
10.10.2.10        srv.oficina.lab  srv.oficina.lab www.oficina.lab
$ podman exec rl-pc4 traceroute -n -w1 10.10.2.10
traceroute to 10.10.2.10 (10.10.2.10), 30 hops max, 60 byte packets
 1  10.20.1.254  0.081 ms  0.020 ms  0.016 ms
 2  10.99.1.1  0.065 ms  0.028 ms  0.025 ms
 3  10.10.2.10  0.048 ms  0.031 ms  0.038 ms
```

## Retos

**1.** El resolvedor de `router` manda `oficina.lab` a `srv`, y `srv` no sabe nada de `sede2.oficina.lab`. Hay que añadir una línea `server=` más específica, que gana a la de `oficina.lab`, y reiniciar ese `dnsmasq` (solo ese: el del DHCP es otro proceso):

```console
$ podman exec rl-router sh -c 'echo "server=/sede2.oficina.lab/10.20.1.254" >> /etc/resolvedor.conf'
$ podman exec rl-router sh -c 'kill $(cat /run/dnsmasq-dns.pid) && sleep 1 && dnsmasq --conf-file=/etc/resolvedor.conf'
$ podman exec rl-pc1 dig +short pc4.sede2.oficina.lab
10.20.1.10
```

La pregunta llega a `router2` por `enlace1`, aunque su `dnsmasq` atienda solo en `sede2`: con `bind-interfaces` escucha en la dirección 10.20.1.254, y Linux entrega a esa dirección los paquetes que llegan por cualquier interfaz.

**2.** `dhcp-host=MAC,nombre,IP`. La dirección reservada no tiene que estar dentro del pool, solo en la misma red:

```console
$ podman exec rl-pc4 cat /sys/class/net/eth0/address
62:4f:3b:7f:6f:e8
$ podman exec rl-router2 sh -c 'echo dhcp-host=62:4f:3b:7f:6f:e8,pc4,10.20.1.10 >> /etc/sede2.conf'
$ podman exec rl-router2 sh -c 'pkill dnsmasq; sleep 1; dnsmasq --conf-file=/etc/sede2.conf'
$ podman exec rl-pc4 sh -c 'ip addr flush dev eth0 && udhcpc -i eth0 -f -q -n'
udhcpc: started, v1.37.0
udhcpc: broadcasting discover
udhcpc: broadcasting select for 10.20.1.10, server 10.20.1.254
udhcpc: lease of 10.20.1.10 obtained from 10.20.1.254, lease time 3600
```

Tu MAC será otra. `ip addr flush` también borra la ruta por defecto, pero el DHCP la devuelve.

**3.** En unos 8 segundos (el `dead 8` del ejercicio 13), OSPF pasa el tráfico entre sedes a `enlace2`. Se ponen en rojo las tres líneas que comprueban `enlace1` a propósito, y **toda la matriz sigue en verde**:

```console
$ podman exec rl-router2 ip link set enlace1 down
$ bash exercises/15-reto-sede2/check.sh | grep -E "✘|Resultado"
  ✘ vecinos en Full por enlace1 y enlace2
  ✘ router aprende la sede 2 por OSPF, por enlace1
  ✘ router2 aprende la DMZ por OSPF, por enlace1
Resultado: 19 correctas, 3 pendientes
$ podman exec rl-router2 ip link set enlace1 up
```

A quien usa la red le da igual el enlace por el que vaya su tráfico, mientras llegue. Por eso una matriz de conectividad comprueba quién llega a quién, y no el camino. Los fallos de los enlaces se vigilan aparte (aquí, con `show ip ospf neighbor`).
