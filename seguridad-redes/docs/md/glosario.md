# Glosario

> Los términos del taller en una o dos frases, con un enlace al sitio donde se ven en práctica. En la guía HTML, la **primera vez** que aparece uno en cada página está subrayado con puntos: pasa el ratón por encima, tócalo o pulsa Enter sobre él para ver la definición sin salir de la página. Los términos de redes (TCP, NAT, conntrack…) están en el [glosario de Redes Linux](../../../redes-linux/docs/md/glosario.md).

## Conceptos

### Tríada CIA

*También:* `CIA`

Las tres propiedades que protege la seguridad: confidencialidad (solo lo lee quien debe), integridad (nadie lo cambia sin que se note) y disponibilidad (funciona cuando se necesita). Ver [00 · Conceptos](00-conceptos.md).

### Superficie de ataque

Todo lo que un atacante puede tocar: equipos que responden, puertos abiertos, servicios y versiones, cuentas y redes alcanzables. Se mide con un reconocimiento y se reduce cerrando lo que no hace falta. Ver [01 · Reconocimiento](../../exercises/01-reconocimiento/README.md).

### Defensa en profundidad

Poner varias capas de protección (firewall perimetral, firewall de host, servicio seguro, logs) para que el fallo de una no lo deje todo abierto. Ver [00 · Conceptos](00-conceptos.md).

### Mínimo privilegio

Que cada equipo, servicio o persona tenga solo el acceso que necesita para su trabajo, y nada más. Ver [00 · Conceptos](00-conceptos.md).

### MITRE ATT&CK

*También:* `ATT&CK`

Catálogo público de tácticas (qué busca el atacante en cada fase) y técnicas (cómo lo consigue) de ataques reales. Es el vocabulario común entre ataque y defensa. Ver [00 · Conceptos](00-conceptos.md).

## Reconocimiento

### Reconocimiento

*También:* `recon`

La fase en la que un atacante averigua qué hay (equipos, puertos, servicios, versiones) antes de actuar. Es también lo primero que hace una auditoría. Ver [01 · Reconocimiento](../../exercises/01-reconocimiento/README.md).

### Escaneo SYN

*También:* `semiabierto`, `half-open`

El escaneo por defecto de `nmap`: manda solo el primer paso del saludo TCP y, si el puerto contesta SYN/ACK, corta con un RST. La conexión no llega a abrirse, así que el programa no se entera, pero la red sí. Ver [01 · Reconocimiento](../../exercises/01-reconocimiento/README.md#paso-6-el-escaneo-visto-desde-el-otro-lado).

### Escaneo connect

*También:* `-sT`

Escaneo que completa el saludo TCP con una conexión normal. Lo usa `nmap` cuando no puede crear paquetes a mano, y lo ve el programa que escucha. Ver [01 · Reconocimiento](../../exercises/01-reconocimiento/README.md#retos).

### Filtrado

*También:* `filtered`

Estado de `nmap` para un puerto del que no llega respuesta (o llega un ICMP de prohibido): hay un firewall en medio. Hace los escaneos mucho más lentos. Ver [02 · Firewall de host](../../exercises/02-firewall-host/README.md#paso-5-lo-que-ve-el-atacante-ahora).

### NSE

*También:* `Nmap Scripting Engine`

Los scripts de `nmap` (`--script`), que hacen preguntas concretas a un servicio, como leer un certificado con `ssl-cert`. Ver [01 · Reconocimiento](../../exercises/01-reconocimiento/README.md#paso-5-lo-que-cuentan-los-servicios).

## Firewalls

### Firewall de host

Firewall que protege a un solo equipo y vive en él, con una cadena `input` para lo que le llega. Complementa al perimetral. Ver [02 · Firewall de host](../../exercises/02-firewall-host/README.md).

### Firewall perimetral

Firewall en el router que separa redes (zonas) y decide qué tráfico pasa de una a otra, con una cadena `forward`. Ver [03 · Firewall perimetral por zonas](../../exercises/03-firewall-zonas/README.md).

### Zona

Grupo de redes (en la práctica, de interfaces del router) con el mismo nivel de confianza: LAN, DMZ, internet. Las políticas del firewall perimetral se escriben por pareja de zonas: qué puede iniciar cada una hacia cada otra. En FortiGate, una zona agrupa interfaces. Ver [03 · Firewall perimetral por zonas](../../exercises/03-firewall-zonas/README.md#paso-1-lo-que-cruza-hoy-el-router).

### DMZ

*También:* `zona desmilitarizada`

Red aparte para los servidores que se publican en internet: si uno cae, el firewall impide que desde ahí se llegue a la LAN. Ver [03 · Firewall perimetral por zonas](../../exercises/03-firewall-zonas/README.md).

### Movimiento lateral

*También:* `lateral movement`

Saltar de un equipo ya tomado a los de su alrededor. Es la táctica TA0008 de MITRE ATT&CK, y lo que la separación en zonas intenta cortar. Ver [03 · Firewall perimetral por zonas](../../exercises/03-firewall-zonas/README.md#paso-1-lo-que-cruza-hoy-el-router).

### Mapa de veredictos

*También:* `vmap`, `verdict map`

Mapa de `nftables` que asocia una clave (un puerto, una interfaz o una pareja de ellas) con un veredicto: `accept`, `drop` o `jump CADENA`. Decide con una sola búsqueda, por muchas entradas que tenga. Ver [03 · Firewall perimetral por zonas](../../exercises/03-firewall-zonas/README.md#paso-3-la-matriz-de-zonas).

### DNAT

*También:* `port forwarding`, `publicar un servicio`, `VIP`

Cambiar la dirección (y a veces el puerto) de destino de lo que llega al router, para publicar un servidor interno en una IP pública. La regla debe mirar la IP de destino; si no, publica un rango entero. En FortiGate se llama IP virtual (VIP). Ver [04 · Publicar servicios con DNAT](../../exercises/04-dnat/README.md).

### Hairpin NAT

*También:* `NAT loopback`, `NAT reflection`

Que los equipos de dentro puedan usar la IP pública de un servicio que también está dentro: el paquete sale hacia el router, da la vuelta y vuelve a entrar. Si cliente y servidor comparten red, hace falta también SNAT. Ver [04 · Publicar servicios con DNAT](../../exercises/04-dnat/README.md#paso-5-la-ip-publica-desde-dentro).

### Política drop

*También:* `policy drop`, `denegar por defecto`

Lo que hace una cadena de `nftables` con lo que ninguna regla ha aceptado: descartarlo en silencio. Convierte las reglas en una lista blanca. Ver [02 · Firewall de host](../../exercises/02-firewall-host/README.md#paso-4-apuntar-y-cerrar).

### Firewall con estado

*También:* `stateful`

Firewall que recuerda las conexiones (con conntrack) y acepta todo lo que pertenece a una ya aceptada con una sola regla: `ct state established,related accept`. Ver [02 · Firewall de host](../../exercises/02-firewall-host/README.md#paso-3-las-reglas-en-orden).

### Drop y reject

*También:* `reject`

Dos formas de bloquear: `drop` descarta sin responder (el otro espera y `nmap` ve `filtered`) y `reject` contesta con un RST o un ICMP (el otro se entera al momento). Ver [02 · Firewall de host](../../exercises/02-firewall-host/README.md#retos).

### NFLOG

*También:* `nflog`, `log group`

Canal del kernel por el que `nftables` entrega los paquetes que apunta una regla `log … group N`. Lo leen `tcpdump -i nflog:N`, `tshark` o `ulogd`. Ver [02 · Firewall de host](../../exercises/02-firewall-host/README.md#paso-6-los-descartes-en-el-log).

### Firewall de salida

*También:* `egress`

Reglas sobre lo que un equipo o una red puede iniciar hacia fuera. En un servidor corta la descarga de herramientas y el canal de mando y control de un intruso. Ver [02 · Firewall de host](../../exercises/02-firewall-host/README.md#retos).

### conntrack

*También:* `tabla de conexiones`, `tabla de sesiones`

La memoria del firewall con estado: una entrada por conexión, con su dirección original, la de respuesta, el estado y un temporizador. `conntrack -L` la lista y `conntrack -D` borra entradas (y corta esas conexiones). En FortiGate, la tabla de sesiones. Ver [05 · conntrack, límites de tasa y logs](../../exercises/05-conntrack/README.md#paso-1-la-tabla-de-conexiones).

### Límite de tasa

*También:* `rate limit`, `limit rate`, `cubo de fichas`, `token bucket`

Dejar pasar como mucho N paquetes o conexiones por unidad de tiempo, con una ráfaga inicial. Con un conjunto dinámico, cada IP de origen tiene su propio límite. Ver [05 · conntrack, límites de tasa y logs](../../exercises/05-conntrack/README.md#paso-5-un-limite-para-cada-ip).

### Lista de bloqueo

*También:* `blocklist`, `cuarentena`

Conjunto de IPs vetadas, mejor con caducidad. Bloquear una IP no corta sus conexiones ya abiertas: hay que borrarlas también de la tabla de conntrack. Ver [05 · conntrack, límites de tasa y logs](../../exercises/05-conntrack/README.md#paso-6-echar-a-un-atacante-que-ya-esta-dentro).

### Fuerza bruta

*También:* `ataque de diccionario`, `brute force`

Probar contraseñas una tras otra, normalmente de listas de contraseñas filtradas. Contra SSH, la defensa de fondo es no aceptar contraseñas. Ver [06 · SSH a fondo](../../exercises/06-ssh/README.md#paso-2-adivinar-una-contrasena).

### Clave de host

*También:* `host key`, `huella`, `fingerprint`, `known_hosts`

La identidad de un servidor SSH. El cliente la guarda en `known_hosts` la primera vez y protesta si cambia. Hay que comprobar su huella por un camino de confianza antes de aceptarla. Ver [06 · SSH a fondo](../../exercises/06-ssh/README.md#paso-3-entrar-con-una-clave).

### Túnel SSH

*También:* `port forwarding`, `ssh -L`, `ssh -D`, `ssh -R`

Llevar otras conexiones dentro de una conexión SSH. Útil para llegar a servicios que solo escuchan en local, y peligroso porque se salta el firewall: se limita con `AllowTcpForwarding` y `PermitOpen`. Ver [06 · SSH a fondo](../../exercises/06-ssh/README.md#paso-5-un-tunel-hasta-un-panel-local).

### Bastión

*También:* `jump host`, `ProxyJump`, `ssh -J`

Único punto de entrada endurecido para administrar una red desde fuera. Con `ssh -J`, la clave privada se queda en el equipo de quien se conecta. Ver [06 · SSH a fondo](../../exercises/06-ssh/README.md#paso-6-un-bastion-para-entrar-desde-fuera).

### Autoridad de certificación

*También:* `CA`, `PKI`, `CA raíz`, `CA intermedia`

Quien firma certificados. Los equipos confían en la CA y, con eso, en todo lo que firma. Su clave privada es lo más delicado de la PKI. Ver [07 · TLS y PKI](../../exercises/07-tls-pki/README.md#paso-2-la-ca-de-la-oficina).

### CSR

*También:* `petición de firma`, `certificate signing request`

Lo que un servidor envía a la CA para que le firme un certificado: su clave pública y el nombre que pide, firmados con su clave privada. La clave privada no viaja. Ver [07 · TLS y PKI](../../exercises/07-tls-pki/README.md#paso-3-un-certificado-para-srv).

### subjectAltName

*También:* `SAN`, `nombre alternativo`

La lista de nombres (y a veces IPs) para los que vale un certificado. Los clientes solo miran esta lista: un certificado válido para otro nombre no sirve. Ver [07 · TLS y PKI](../../exercises/07-tls-pki/README.md#paso-4-confiar-en-la-ca).

### mTLS

*También:* `TLS mutuo`, `certificado de cliente`

TLS en el que también el cliente presenta un certificado, y el servidor solo acepta los firmados por su CA. Sin certificado no hay conexión. Ver [07 · TLS y PKI](../../exercises/07-tls-pki/README.md#paso-5-tls-mutuo-para-el-panel).


### VPN

*También:* `red privada virtual`, `túnel`

Un túnel cifrado por una red que no es de fiar (internet) que hace que dos redes, o un equipo y una red, se vean como si estuvieran conectados directamente. Para quien mira el cable, solo hay paquetes cifrados entre dos IP públicas. Ver [08 · VPN con WireGuard](../../exercises/08-vpn-wireguard/README.md#paso-6-lo-que-se-ve-en-el-cable).

### WireGuard

*También:* `wg`, `wg show`

VPN moderna del kernel de Linux: cada extremo tiene un par de claves y conoce la pública del otro, sin nada que negociar. Va por UDP y no contesta a quien no traiga una clave conocida. Ver [08 · VPN con WireGuard](../../exercises/08-vpn-wireguard/README.md#paso-3-el-túnel-de-ana).

### allowed-ips

*También:* `cryptokey routing`, `AllowedIPs`

En WireGuard, las direcciones que pueden venir de un par y las que se le envían cifradas con su clave. Filtra el origen al recibir, pero no crea rutas. Ver [08 · VPN con WireGuard](../../exercises/08-vpn-wireguard/README.md#paso-3-el-túnel-de-ana).

### IPsec

*También:* `strongSwan`, `swanctl`, `charon`

El estándar de VPN entre sedes que entienden todos los firewalls. Tiene dos fases: IKE negocia y autentica, ESP cifra el tráfico. En Linux, el kernel cifra y el demonio charon negocia. Ver [09 · IPsec entre sedes](../../exercises/09-ipsec/README.md#paso-3-la-configuración).

### IKE

*También:* `fase 1`, `IKEv2`, `IKE_SA_INIT`, `IKE_AUTH`

El protocolo con el que los dos extremos de IPsec se autentican y acuerdan propuestas, selectores y claves (UDP 500 y 4500). Si las propuestas no coinciden, responde `NO_PROPOSAL_CHOSEN`. Ver [09 · IPsec entre sedes](../../exercises/09-ipsec/README.md#paso-4-negociar).

### ESP

*También:* `fase 2`, `SA`, `SPI`, `CHILD_SA`

El protocolo IP 50, que lleva el tráfico cifrado de IPsec. Cada sentido usa una SA (algoritmo y clave), identificada por su SPI. Con NAT por medio, viaja dentro de UDP 4500. Ver [09 · IPsec entre sedes](../../exercises/09-ipsec/README.md#paso-5-las-sa-por-dentro).

### Selectores de tráfico

*También:* `traffic selectors`, `local_ts`, `remote_ts`, `TS_UNACCEPTABLE`

En IPsec, las redes que viajan por el túnel. Cada lado declara las suyas al revés que el otro; si no encajan, el túnel no levanta. Ver [09 · IPsec entre sedes](../../exercises/09-ipsec/README.md#paso-3-la-configuración).

### PSK

*También:* `clave compartida`, `pre-shared key`

Un secreto igual en los dos extremos con el que se autentican. Es sencilla, pero hay que hacerla llegar a los dos lados y cambiarla en todos a la vez; los certificados evitan las dos cosas. Ver [09 · IPsec entre sedes](../../exercises/09-ipsec/README.md#paso-3-la-configuración).

### Interfaz xfrm

*También:* `xfrm`, `if_id`, `IPsec basado en rutas`, `route-based`

Una interfaz para IPsec: lo que se enruta por ella se cifra con las SA de su `if_id`, y lo que llega descifrado aparece como entrado por ella. Permite tratar el túnel como una zona más del firewall. Ver [09 · IPsec entre sedes](../../exercises/09-ipsec/README.md#paso-2-una-interfaz-para-el-túnel).

### Proxy

*También:* `proxy explícito`, `proxy web`, `Squid`, `http_proxy`

Un intermediario que recibe la petición HTTP del cliente y la hace en su nombre. Al ver la petición entera, puede apuntar la URL, bloquear dominios o descargas y pedir usuario. Para que sirva, el firewall tiene que cerrar el camino directo. Ver [10 · Proxy y proxy inverso](../../exercises/10-proxy/README.md#paso-2-squid-en-el-router).

### CONNECT

*También:* `TCP_TUNNEL`, `túnel del proxy`

El método con el que un cliente pide al proxy un túnel hacia un servidor HTTPS. Del túnel, el proxy solo sabe el nombre y el puerto, no la URL ni el contenido. Ver [10 · Proxy y proxy inverso](../../exercises/10-proxy/README.md#paso-4-lo-que-el-proxy-ve-con-https).

### Inspección TLS

*También:* `ssl_bump`, `deep-inspection`, `certificate-inspection`, `descifrado TLS`

Descifrar el HTTPS en el proxy o el firewall: se hace pasar por el servidor con certificados que firma su propia CA, que los equipos tienen que tener instalada. Sin descifrar, solo se ve el nombre del servidor. Ver [10 · Proxy y proxy inverso](../../exercises/10-proxy/README.md#paso-4-lo-que-el-proxy-ve-con-https).

### Proxy inverso

*También:* `reverse proxy`, `nginx`, `proxy_pass`, `terminación TLS`

Un proxy delante de los servidores: recibe lo que llega de fuera, termina el TLS y reenvía a la aplicación, que deja de dar la cara. Es buen sitio para cabeceras de seguridad, límites de ritmo y registros. Ver [10 · Proxy y proxy inverso](../../exercises/10-proxy/README.md#paso-5-nginx-delante-de-la-web-de-srv).

### HSTS

*También:* `Strict-Transport-Security`

Una cabecera que le dice al navegador que, durante un tiempo, ese sitio solo se abre por HTTPS, aunque se escriba `http://`. Ver [10 · Proxy y proxy inverso](../../exercises/10-proxy/README.md#paso-5-nginx-delante-de-la-web-de-srv).

## La LAN

### IP duplicada

Dos equipos con la misma IP en una red. Los demás apuntan en su tabla ARP la MAC del último que han oído, y su tráfico va a uno u otro: la red «va y viene». Se ve con `arping`, que recibe respuestas de dos MAC. Ver [13 · Fallos en la LAN](../../exercises/13-fallos-lan/README.md#paso-3-diagnóstico-dos-equipos-con-la-misma-ip).

### Servidor DHCP no autorizado

*También:* `rogue DHCP`

Un servidor DHCP que nadie ha puesto en la red, a menudo un router wifi doméstico. Los equipos nuevos se quedan con la primera oferta que llega, y quien da la oferta elige su puerta de enlace y su DNS. Ver [13 · Fallos en la LAN](../../exercises/13-fallos-lan/README.md#paso-5-el-portátil-nuevo-no-tiene-red).

### Inspección ARP

*También:* `Dynamic ARP Inspection`, `DAI`

Función de un switch gestionable que descarta las respuestas ARP que asocian una IP con una MAC que no le corresponde. Protege a todos los equipos de la red sin tocarlos. Ver [13 · Fallos en la LAN](../../exercises/13-fallos-lan/README.md#paso-6-defensa-en-el-switch).

### DHCP snooping

Función de un switch gestionable: solo los puertos de confianza (el del servidor DHCP de verdad) pueden enviar respuestas de servidor DHCP. Ver [13 · Fallos en la LAN](../../exercises/13-fallos-lan/README.md#paso-6-defensa-en-el-switch).
