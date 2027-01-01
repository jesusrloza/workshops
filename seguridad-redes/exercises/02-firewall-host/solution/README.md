# Soluciones · 02

**1.**
```console
$ podman exec rl-srv nft -a list chain inet filtro entrada | grep -E 'established|log'
		ct state established,related accept # handle 2
		log prefix "srv-descarta " group 1 # handle 10
$ podman exec rl-srv nft delete rule inet filtro entrada handle 2
$ podman exec rl-srv curl -s --max-time 3 http://198.51.100.80/; echo "rc=$?"
rc=28
$ podman exec rl-pc1 curl -s --max-time 3 http://10.10.2.10/; echo "rc=$?"
Hola desde srv
rc=0
$ podman exec rl-srv nft insert rule inet filtro entrada ct state established,related accept
$ podman exec rl-srv curl -s http://198.51.100.80/
Bienvenido a internet
```
Deja de funcionar todo lo que **inicia** `srv`: su `curl` sale, pero la respuesta de `web` llega a un puerto alto de `srv` que ninguna regla acepta, y se descarta (`rc=28` es tiempo agotado). La web sigue funcionando para `pc1` porque cada paquete de esa conexión va al puerto 80, y `tcp dport { 53, 80, 443 } accept` los acepta uno a uno, sin estado. Funciona, pero es más lento (cada paquete recorre la lista) y menos seguro: sin la regla de estado tampoco hay `invalid`. `nft insert` la pone al principio, que es su sitio.

**2.**
```console
$ podman exec rl-srv nft add rule inet filtro entrada ip saddr 10.10.1.0/24 meta l4proto tcp reject with tcp reset
$ podman exec rl-srv nft add rule inet filtro entrada ip saddr 10.10.1.0/24 reject with icmpx admin-prohibited
$ podman exec rl-srv nft list chain inet filtro entrada | tail -5
		log prefix "srv-descarta " group 1
		ip saddr 10.10.1.0/24 meta l4proto tcp reject with tcp reset
		ip saddr 10.10.1.0/24 reject with icmpx admin-prohibited
	}
}
$ podman exec rl-pc3 nmap -n -Pn -p 22,5000 10.10.2.10 | grep tcp
22/tcp   closed ssh
5000/tcp closed upnp
$ podman exec rl-pc3 nmap -n -Pn -sU -p 5000 10.10.2.10 | grep udp
5000/udp filtered upnp
$ podman exec rl-pc3 curl -s --max-time 3 http://10.10.2.10:8080/; echo "rc=$?"
rc=7
$ podman exec rl-pc3 nmap -n 10.10.2.10 | grep -E 'Not shown|done'
Not shown: 997 closed tcp ports (reset)
Nmap done: 1 IP address (1 host up) scanned in 0.12 seconds
$ podman exec rl-atacante ip route add 10.10.0.0/16 via 198.51.100.2
$ podman exec rl-atacante nmap -n 10.10.2.10 | grep -E 'Not shown|done'
Not shown: 997 filtered tcp ports (no-response)
Nmap done: 1 IP address (1 host up) scanned in 4.81 seconds
$ podman exec rl-atacante ip route del 10.10.0.0/16 via 198.51.100.2
```
Desde la oficina, TCP vuelve a parecer `closed` y el `curl` a un puerto sin servicio falla al momento (`rc=7`, no se pudo conectar) en lugar de esperar 3 s. En UDP, el ICMP *administratively prohibited* hace que `nmap` diga `filtered` (sabe que hay un firewall). Desde internet nada cambia: silencio y lentitud. Siguen apuntándose en el log, porque las reglas `reject` van después del `log`.

Es un equilibrio: `drop` hace más lento al atacante, `reject` hace la vida más fácil a los tuyos. Un criterio habitual es `reject` hacia dentro y `drop` hacia fuera. Para dejarlo como estaba, borra las dos reglas por su *handle* (`nft -a list chain inet filtro entrada`).

**3.**
```console
$ podman exec rl-srv nft -a list chain inet filtro entrada | grep log
		log prefix "srv-descarta " group 1 # handle 10
$ podman exec rl-srv nft replace rule inet filtro entrada handle 10 counter limit rate 5/second counter log prefix '"srv-descarta "' group 1
$ podman exec rl-pc3 nmap -n 10.10.2.10 | grep 'Not shown'
Not shown: 997 filtered tcp ports (no-response)
$ podman exec rl-srv nft list chain inet filtro entrada | grep log
		counter packets 1995 bytes 87776 limit rate 5/second burst 5 packets counter packets 28 bytes 1228 log prefix "srv-descarta " group 1
```
Para contar no hace falta capturar: `counter` cuenta los paquetes que llegan a ese punto de la regla. El primero ve las 1995 sondas que acabaron en la política `drop` (1000 puertos menos los 3 abiertos, casi todas dos veces por los reintentos), y el segundo, las 28 que dejó pasar el límite: las 5 del `burst` y unas 5 por segundo durante los 4,5 s del escaneo. Sin límite, serían 1995 líneas, y un atacante podría llenar el disco o esconder lo importante entre ruido. El precio es no apuntarlo todo: en el 05 verás cómo apuntar poco sin perder lo importante. Para dejarla como estaba:

```console
$ podman exec rl-srv nft replace rule inet filtro entrada handle 10 log prefix '"srv-descarta "' group 1
```

> Con una captura de `nflog:1` sin `-c` también podrías contar, pero no se para sola: en Ubuntu, AppArmor no deja pararla con `pkill`, y mientras siga viva se queda con el canal 1 y las capturas siguientes salen vacías. Si te pasa, `bash scripts/escenario.sh 02`.

**4.**
```console
$ podman exec rl-srv nft add chain inet filtro salida '{ type filter hook output priority filter; policy drop; }'
$ podman exec rl-srv nft add rule inet filtro salida ct state established,related accept
$ podman exec rl-srv nft add rule inet filtro salida oifname lo accept
$ podman exec rl-srv nft add rule inet filtro salida log prefix '"srv-sale "' group 1
$ podman exec rl-srv curl -s --max-time 3 http://198.51.100.80/; echo "rc=$?"
rc=28
$ podman exec rl-pc1 curl -s --max-time 3 http://10.10.2.10/
Hola desde srv
$ podman exec rl-pc1 dig +short www.oficina.lab
srv.oficina.lab.
10.10.2.10
$ podman exec rl-pc1 ping -c1 -W1 10.10.2.10 | grep received
1 packets transmitted, 1 received, 0% packet loss, time 0ms
$ podman exec rl-srv nft delete chain inet filtro salida
```
La misma regla de estado sirve en las dos direcciones: en la salida deja pasar las **respuestas** de `srv` (la web, el DNS, el ping) y nada más. Un servidor rara vez necesita iniciar conexiones, y si las necesita (actualizaciones, NTP, un DNS al que reenviar), se abren una a una. Es de los controles más útiles y menos usados: corta la descarga de herramientas y el canal con el que un intruso controla el equipo (*command and control*). El `log` de la salida te diría además qué intenta hacer `srv` por su cuenta.
