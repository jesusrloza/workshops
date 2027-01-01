# Soluciones · 05

**1.**
```console
$ podman exec rl-atacante sh -c 'for i in $(seq 15); do curl -s -o /dev/null --max-time 1 http://198.51.100.2/; done'
$ podman exec -it rl-router sh
router:/# conntrack -L 2>/dev/null | awk '{ for (i = 1; i <= NF; i++) if ($i ~ /^src=/) { print $i; break } }' | sort | uniq -c | sort -rn
     47 src=198.51.100.66
      2 src=198.51.100.80
      2 src=10.10.1.10
```
El `awk` se queda con el primer `src=` de cada línea, que es el origen de la conexión original (el segundo es el de la respuesta). El atacante tiene 47 entradas, más que peticiones en la ráfaga: son conexiones ya cerradas que el router recuerda en `TIME_WAIT` durante dos minutos, también las de pruebas anteriores. Las que descartó el ritmo no están: un paquete descartado no llega a crear su entrada. Es la manera rápida de saber **quién** está llenando la tabla, y es lo primero que se mira cuando `conntrack -C` se dispara. En FortiGate, el equivalente es el *top* de sesiones por origen del panel de FortiView.

**2.**
```console
router:/# nft add set inet filtro conexiones '{ type ipv4_addr; flags dynamic; }'
router:/# nft insert rule inet filtro wan_dmz ct state new add @conexiones '{ ip saddr ct count over 3 }' counter drop
router:/# exit
$ for i in 1 2 3 4; do podman exec -d rl-atacante sh -c 'sleep 6 | nc -w 3 198.51.100.2 80'; done
$ podman exec rl-router conntrack -L -p tcp --state ESTABLISHED -s 198.51.100.66
tcp      6 431998 ESTABLISHED src=198.51.100.66 dst=198.51.100.2 sport=39656 dport=80 src=10.10.2.10 dst=198.51.100.66 sport=80 dport=39656 [ASSURED] mark=0 use=1
tcp      6 431998 ESTABLISHED src=198.51.100.66 dst=198.51.100.2 sport=39672 dport=80 src=10.10.2.10 dst=198.51.100.66 sport=80 dport=39672 [ASSURED] mark=0 use=1
tcp      6 431998 ESTABLISHED src=198.51.100.66 dst=198.51.100.2 sport=58692 dport=80 src=10.10.2.10 dst=198.51.100.66 sport=80 dport=58692 [ASSURED] mark=0 use=1
conntrack v1.4.8 (conntrack-tools): 3 flow entries have been shown.
$ podman exec rl-router nft list chain inet filtro wan_dmz
table inet filtro {
	chain wan_dmz {
		ct state new add @conexiones { ip saddr ct count over 3 } counter packets 2 bytes 120 drop
		ip saddr @bloqueados drop
		ct state new add @ritmo { ip saddr limit rate over 2/second burst 5 packets } counter packets 11 bytes 660 drop
		ct status dnat accept
	}
}
$ podman exec rl-web curl -s http://198.51.100.2/
Hola desde srv
```
Tres conexiones abiertas y la cuarta descartada: el contador marca 2 paquetes, el SYN y su reintento. `web` no lo nota, porque cuenta aparte. Es la defensa contra los ataques **lentos**, como *Slowloris*, que abren muchas conexiones y las mantienen vivas con un byte de vez en cuando: el ritmo es bajo, así que el límite del paso 5 no los ve, pero agotan los huecos del servidor. El ritmo y el número de conexiones se complementan.

Cuidado con las IPs compartidas: detrás de un NAT (una empresa, una red móvil) hay muchas personas con la misma IP. Un `ct count over 3` las dejaría sin web. Por eso los límites reales son más altos que los de este laboratorio.

**3.**
```console
$ podman exec -d rl-atacante sh -c 'sleep 30 | nc 198.51.100.2 80'
$ podman exec rl-router sysctl -w net.netfilter.nf_conntrack_tcp_timeout_established=3600
net.netfilter.nf_conntrack_tcp_timeout_established = 3600
$ podman exec -d rl-atacante sh -c 'sleep 30 | nc 198.51.100.2 80'
$ podman exec rl-router conntrack -L -p tcp --state ESTABLISHED
tcp      6 3548 ESTABLISHED src=198.51.100.66 dst=198.51.100.2 sport=39706 dport=80 src=10.10.2.10 dst=198.51.100.66 sport=80 dport=39706 [ASSURED] mark=0 use=1
conntrack v1.4.8 (conntrack-tools): 4 flow entries have been shown.
tcp      6 3598 ESTABLISHED src=198.51.100.66 dst=198.51.100.2 sport=55342 dport=80 src=10.10.2.10 dst=198.51.100.66 sport=80 dport=55342 [ASSURED] mark=0 use=1
tcp      6 3548 ESTABLISHED src=198.51.100.66 dst=198.51.100.2 sport=39696 dport=80 src=10.10.2.10 dst=198.51.100.66 sport=80 dport=39696 [ASSURED] mark=0 use=1
tcp      6 431997 ESTABLISHED src=198.51.100.66 dst=198.51.100.2 sport=55330 dport=80 src=10.10.2.10 dst=198.51.100.66 sport=80 dport=55330 [ASSURED] mark=0 use=1
```
La conexión abierta antes del cambio (puerto 55330) sigue con su cuenta de 5 días, y la de después (55342) empieza con una hora. Las otras dos son de pruebas anteriores. El valor nuevo se aplica cuando a una entrada **le llega un paquete**: si la conexión vieja vuelve a tener tráfico, pasa a contar una hora; si se queda callada, se queda con sus 5 días. Si quieres que el cambio se aplique a todas ya, borra la tabla con `conntrack -F` (corta todas las conexiones del router: mejor en una ventana de mantenimiento).

Una hora es un compromiso: con menos, la tabla se vacía antes de conexiones muertas (clientes que desaparecieron sin cerrar), pero se cortan las sesiones legítimas que pasan mucho rato calladas, como un SSH abierto sin teclear. Para esas, el remedio es que el cliente mande algo de vez en cuando (`ServerAliveInterval` en SSH, en el 06).

El `sysctl` vale solo hasta que se reinicie el router. Para que dure, va en `/etc/sysctl.d/`. Vuelve a dejarlo como estaba:

```console
$ podman exec rl-router sysctl -w net.netfilter.nf_conntrack_tcp_timeout_established=432000
net.netfilter.nf_conntrack_tcp_timeout_established = 432000
```

**4.**
```console
$ podman exec -it rl-router sh
router:/# nft -a list chain inet filtro wan_dmz | grep @ritmo
		ct state new add @ritmo { ip saddr limit rate over 2/second burst 5 packets } counter packets 0 bytes 0 drop # handle 19
router:/# nft replace rule inet filtro wan_dmz handle 19 ct state new add @ritmo '{ ip saddr limit rate over 2/second burst 5 packets }' add @bloqueados '{ ip saddr timeout 1m }' counter drop
router:/# exit
$ podman exec rl-atacante sh -c 'for i in $(seq 10); do curl -s -o /dev/null -w "%{http_code} " --max-time 1 http://198.51.100.2/; done; echo'
200 200 200 200 200 000 000 000 000 000 
$ podman exec rl-router nft list set inet filtro bloqueados | grep elem
		elements = { 198.51.100.66 timeout 1m expires 54s851ms }
```
Ahora la sexta petición no solo se descarta: mete al atacante en `@bloqueados`, y a partir de ahí no pasa **nada** durante un minuto, ni siquiera al ritmo permitido. Es lo que hace `fail2ban` leyendo logs, pero dentro del kernel y sin leer nada. El *handle* depende de cómo hayas llegado aquí (19 con `escenario.sh 05`): usa el tuyo.

Dos precauciones antes de hacerlo en serio. Primero, un veto automático es un arma para el atacante: si puede falsificar el origen, puede hacer que vetes a un cliente legítimo (con TCP es difícil, porque hace falta completar el saludo; con UDP es fácil). Segundo, deja fuera las IPs que no deben vetarse nunca, como las de tu propia administración o la de un socio, con un conjunto de excepciones que se mire antes.

Para dejarlo como al final del ejercicio: `bash scripts/escenario.sh 05`.
