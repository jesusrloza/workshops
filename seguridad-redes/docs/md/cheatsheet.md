# Cheat sheet de comandos

> Los comandos del taller, agrupados por tarea. Los de redes (`ip`, `ss`, `tcpdump`, `nft` básico) están en el [cheat sheet de Redes Linux](../../../redes-linux/docs/md/cheatsheet.md).

## El laboratorio

```console
$ podman build -t localhost/rl-sec:1 rl-sec/    # la imagen del taller (una vez)
$ bash scripts/escenario.sh oficina             # la oficina de Redes Linux con el atacante
$ bash scripts/escenario.sh 02                  # la oficina tal como queda al final del 02
$ bash scripts/escenario.sh 03                  # …y al final del 03 (firewall por zonas en el router)
$ bash scripts/escenario.sh 04                  # …y al final del 04 (DNAT solo a la IP pública)
$ bash scripts/escenario.sh 05                  # …del 05 (log limitado, ritmo por IP y lista de bloqueo)
$ bash scripts/escenario.sh 06                  # …del 06 (SSH con claves; srv de bastión)
$ bash scripts/escenario.sh 07                  # …del 07 (CA en pc2, HTTPS firmado y panel con mTLS)
$ bash scripts/topologia.sh                     # equipos, interfaces, IPs y redes
$ bash scripts/cleanup.sh                       # borrarlo todo (pregunta antes)
```

## Reconocimiento con nmap (01)

| Comando | Para qué |
|---|---|
| `nmap -n -sn 10.10.1.0/24` | Equipos vivos (ARP en tu red; ping, SYN 443 y ACK 80 fuera de ella) |
| `nmap -n -sn -PE RED` | Equipos vivos, solo con ping |
| `nmap -n IP` | Los 1000 puertos TCP más habituales (escaneo SYN) |
| `nmap -n -p- IP` / `-p 22,80` / `-p 20-25` | Todos los puertos / unos concretos / un rango |
| `nmap -n -sU -p 53,67,161 IP` | Puertos UDP |
| `nmap -n -sT -p 80 IP` | Escaneo connect (completa el saludo) |
| `nmap -n -sV -p 53 IP` | Programa y versión |
| `nmap -n -p 443 --script ssl-cert IP` | Leer el certificado TLS |
| `--reason` · `-Pn` · `-oN archivo` | Por qué decide el estado · sin detección previa · guardar |

Estados: `open` (contesta el servicio), `closed` (RST o ICMP *port unreachable*: no hay nada), `filtered` (silencio o ICMP de prohibido: hay un firewall), `open|filtered` (UDP sin respuesta).

## Firewall de host con nftables (02)

```console
srv:/# nft add table inet filtro
srv:/# nft add chain inet filtro entrada '{ type filter hook input priority filter; policy accept; }'
srv:/# nft add rule inet filtro entrada ct state established,related accept
srv:/# nft add rule inet filtro entrada tcp dport '{ 80, 443 }' accept
srv:/# nft add rule inet filtro entrada log prefix '"srv-descarta "' group 1
srv:/# nft chain inet filtro entrada '{ policy drop; }'      # la política, al final
```

| Comando | Para qué |
|---|---|
| `nft list ruleset` / `nft list chain inet T C` | Ver todas las reglas / una cadena |
| `nft -a list chain inet T C` | Ver los números (*handle*) de las reglas |
| `nft insert rule …` / `nft add rule …` | Regla al principio / al final |
| `nft replace rule inet T C handle N …` / `nft delete rule inet T C handle N` | Cambiar / borrar una regla |
| `… reject with tcp reset` / `… reject with icmpx admin-prohibited` | Rechazar en lugar de descartar |
| `… limit rate 5/second log …` / `… counter …` | Limitar el log / contar paquetes |
| `nft list ruleset > archivo` / `nft -f archivo` / `nft flush ruleset` | Guardar / cargar / borrar todo |
| `tcpdump -c N -U -ni nflog:1 -w archivo` | Capturar lo que apunta `log group 1` |
| `tshark -r archivo -T fields -e nflog.prefix -e ip.src -e tcp.dstport` | Leer el prefijo de cada línea del log |

## Firewall perimetral por zonas (03)

```console
router:/# nft add chain inet filtro reenvio '{ type filter hook forward priority filter; policy accept; }'
router:/# nft add rule inet filtro reenvio ct state established,related accept
router:/# nft add chain inet filtro lan_dmz                              # una cadena por casilla con condiciones
router:/# nft add rule inet filtro lan_dmz tcp dport '{ 80, 443 }' accept
router:/# nft add map inet filtro zonas '{ type ifname . ifname : verdict; }'
router:/# nft add element inet filtro zonas '{ "lan" . "wan" : accept, "lan" . "dmz" : jump lan_dmz }'
router:/# nft add rule inet filtro reenvio iifname . oifname vmap @zonas
router:/# nft add rule inet filtro reenvio log prefix '"fw-descarta "' group 1
router:/# nft chain inet filtro reenvio '{ policy drop; }'
```

| Comando | Para qué |
|---|---|
| `nft list map inet T M` | Ver la matriz de zonas |
| `nft add element …` / `nft delete element inet T M '{ "a" . "b" }'` | Abrir o cerrar una casilla (para cambiarla: borrar y añadir) |
| `ct status dnat accept` | Aceptar solo lo que el router publicó con DNAT |
| `log prefix '"P "' group 1 drop` | Apuntar y descartar en una sola regla |

## Publicar servicios con DNAT (04)

```console
router:/# nft -a list chain ip nat prerouting                                    # las reglas, con su handle
router:/# nft add rule ip nat prerouting ip daddr 198.51.100.2 tcp dport '{ 80, 443 }' dnat to 10.10.2.10
router:/# nft add rule ip nat prerouting ip daddr 198.51.100.2 tcp dport 8080 dnat to 10.10.2.10:80
router:/# conntrack -L -p tcp --dport 443                                         # original y respuesta
```

| Comando | Para qué |
|---|---|
| `nft replace rule ip nat prerouting handle N …` | Cambiar una regla en su sitio |
| `nft insert rule ip nat postrouting ip saddr IP oifname wan snat to IP_PÚBLICA` | Que un equipo salga con su propia IP (delante del `masquerade`) |
| `nft add chain inet T traza '{ type filter hook prerouting priority raw; }'` + `… meta nftrace set 1` | Marcar paquetes para seguirlos |
| `timeout 4 nft monitor trace` | Ver por qué cadenas y reglas pasa cada paquete marcado |

## conntrack, límites de tasa y logs (05)

```console
router:/# conntrack -L -p tcp --state ESTABLISHED -s 198.51.100.66             # conexiones de una IP
router:/# timeout 4 conntrack -E -p tcp                                         # eventos en directo
router:/# conntrack -D -s 198.51.100.66                                         # cortar sus conexiones
router:/# nft replace rule inet filtro reenvio handle N counter limit rate 10/second counter log prefix '"fw-descarta "' group 1
router:/# nft add set inet filtro ritmo '{ type ipv4_addr; flags dynamic; timeout 1m; }'
router:/# nft insert rule inet filtro wan_dmz ct state new add @ritmo '{ ip saddr limit rate over 2/second burst 5 packets }' counter drop
router:/# nft add element inet filtro bloqueados '{ 198.51.100.66 timeout 10m }'
```

| Comando | Para qué |
|---|---|
| `conntrack -C` / `sysctl net.netfilter.nf_conntrack_max` | Cuántas conexiones hay / cuántas caben |
| `sysctl -w net.netfilter.nf_conntrack_tcp_timeout_established=3600` | Olvidar antes las conexiones calladas |
| `counter` | Contar lo que llega a ese punto de una regla |
| `add @SET { ip saddr ct count over N } drop` | Como mucho N conexiones a la vez por IP |

## SSH a fondo (06)

```console
srv:/# ssh-keygen -A && /usr/sbin/sshd                                          # claves de host y servidor
pc1:/# ssh-keygen -t ed25519 -C ana@pc1                                         # un par de claves
pc1:/# ssh-keyscan -t ed25519 srv.oficina.lab > /tmp/srv.pub && ssh-keygen -lf /tmp/srv.pub   # la huella del servidor
srv:/# sshd -t && kill -HUP $(cat /run/sshd.pid)                                # comprobar y recargar
srv:/# sshd -T -C user=ana,host=pc1,addr=10.10.1.10                             # configuración efectiva para ana
pc1:/# ssh -f -N -L 8080:127.0.0.1:8080 ana@srv.oficina.lab                     # túnel local
web:/# ssh -J ana@198.51.100.2 ana@10.10.1.10                                   # saltar por el bastión
```

| Opción de `sshd` | Para qué |
|---|---|
| `PasswordAuthentication no` + `KbdInteractiveAuthentication no` | Solo claves |
| `PermitRootLogin no` / `AllowUsers U` | Sin `root` / solo quien está en la lista |
| `Match User U` + `AllowTcpForwarding local` + `PermitOpen H:P` | Túneles solo para U y solo a esos destinos |
| `TrustedUserCAKeys ARCHIVO` | Aceptar claves firmadas por una CA de SSH |

## TLS y PKI (07)

```console
pc1:/# openssl s_client -connect www.oficina.lab:443 -servername www.oficina.lab </dev/null   # qué presenta el servidor
pc2:/# openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout ca.key -out ca.crt -days 3650 -subj "/CN=CA"
srv:/# openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout www.key -out www.csr -subj "/CN=www.oficina.lab"
pc2:/# openssl x509 -req -in www.csr -CA ca.crt -CAkey ca.key -days 90 -extfile servidor.ext -out www.crt
pc1:/# curl --cert ana.crt --key ana.key https://srv.oficina.lab:8443/          # mTLS
```

| Comando | Para qué |
|---|---|
| `openssl x509 -in C -noout -subject -issuer -dates -ext subjectAltName` | Leer un certificado |
| `openssl x509 -noout -checkend SEGUNDOS` | ¿Caduca antes de ese plazo? (código de salida) |
| `openssl verify -CAfile ca.crt [-untrusted intermedia.crt] C` | Comprobar la cadena |
| `socat openssl-listen:P,cert=…,key=…,cafile=…,verify=1 tcp:…` | Servidor TLS que exige certificado de cliente |

