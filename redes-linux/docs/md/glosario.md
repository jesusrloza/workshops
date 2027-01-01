# Glosario

> Los términos del taller en una o dos frases, con un enlace al sitio donde se ven en práctica. En la guía HTML, la **primera vez** que aparece uno en cada página está subrayado con puntos: pasa el ratón por encima, tócalo o pulsa Enter sobre él para ver la definición sin salir de la página.

## Modelos y capas

### Modelo OSI

*También:* `OSI`

Modelo de referencia que divide la comunicación en red en 7 capas, de la física (1) a la aplicación (7). No se implementa tal cual, pero es el vocabulario común: "switch de capa 2", "firewall de capa 7". Ver [00 · Conceptos](00-conceptos.md).

### TCP/IP

El conjunto de protocolos de internet y su modelo de 4 capas: acceso a la red, internet (IP), transporte (TCP y UDP) y aplicación. Es el que usan de verdad los sistemas. Ver [00 · Conceptos](00-conceptos.md).

### Encapsulación

Al enviar, cada capa añade su cabecera delante de lo que le entrega la capa de arriba; al recibir, cada una quita la suya. Por eso una captura muestra Ethernet, dentro IP y dentro TCP o ICMP. Ver [00 · Conceptos](00-conceptos.md).

### Trama

*También:* `tramas`

Lo que viaja por la capa de enlace: una cabecera Ethernet (MAC de origen y de destino, y qué lleva dentro) y su contenido. Es lo que reparte un switch. Ver [03 · Capa 2](../../exercises/03-capa2/README.md).

### Cabecera

*También:* `cabeceras`

Los datos de control que cada capa pone delante de su contenido: direcciones, puertos, TTL, tipo de lo que va dentro… `tcpdump -v` las muestra enteras. Ver [00 · Conceptos](00-conceptos.md).

## Interfaces y direcciones

### Interfaz de red

*También:* `interfaz` · `interfaces`

Cada punto por el que un equipo se conecta a una red: una tarjeta física, la WiFi, un cable virtual o el loopback. `ip link` las lista. Ver [01, paso 1](../../exercises/01-tu-maquina/README.md).

### Loopback

La interfaz `lo`: una red interna del propio equipo, siempre con `127.0.0.1`. Lo que se envía por ella no sale del equipo. Ver [00b, paso 5](../../exercises/00b-laboratorio/README.md).

### Dirección MAC

*También:* `MAC` · `MACs`

Dirección de capa 2 de una interfaz, de 48 bits (`0e:c0:13:58:68:38`). Solo tiene sentido dentro de la red local: no cruza routers. Ver [03 · Capa 2](../../exercises/03-capa2/README.md).

### IPv4

Dirección de capa 3 de 32 bits, escrita como cuatro números de 0 a 255 (`10.10.1.20`). Va siempre con un prefijo que dice qué parte es la red. Ver [02 · Subredes](../../exercises/02-subredes/README.md).

### IPv6

La versión de IP con direcciones de 128 bits, en hexadecimal (`fe80::9071:b7ff:fe5d:37cd`). Linux la activa por defecto en todas las interfaces. Se trabaja en el bloque 3. Ver [00b, paso 5](../../exercises/00b-laboratorio/README.md).

### Prefijo

*También:* `CIDR` · `prefijos`

El `/24` de `10.10.1.20/24`: cuántos bits de la izquierda identifican la red. El resto identifica al equipo dentro de ella. Ver [02, paso 3](../../exercises/02-subredes/README.md).

### Máscara de red

*También:* `máscara`

El prefijo escrito como dirección: `/24` es `255.255.255.0`. Es la forma antigua, pero aún aparece en muchas configuraciones. Ver [02, paso 3](../../exercises/02-subredes/README.md).

### Dirección de red

La primera dirección de una red (todos los bits de equipo a 0), que da nombre a la red: `10.10.1.0/24`. No se asigna a ningún equipo. Ver [02, paso 3](../../exercises/02-subredes/README.md).

### Broadcast

La dirección que llega a todos los equipos de una red: en IPv4, la última de la red (`10.10.1.255`); en Ethernet, la MAC `ff:ff:ff:ff:ff:ff`. Un switch reparte el broadcast por todos sus puertos. Ver [02, paso 3](../../exercises/02-subredes/README.md) y [03, paso 7](../../exercises/03-capa2/README.md).

### Subred

*También:* `subredes`

Cada trozo en que se divide una red alargando el prefijo: `10.20.0.0/24` en cuatro `/26`. Sirve para separar equipos por función o por nivel de confianza. Ver [02, paso 6](../../exercises/02-subredes/README.md).

### Rangos privados

*También:* `RFC 1918`

`10.0.0.0/8`, `172.16.0.0/12` y `192.168.0.0/16`: direcciones para redes internas, que no existen en internet. Para salir, un router las traduce con NAT. Ver [02, paso 5](../../exercises/02-subredes/README.md).

### Link-local

*También:* `enlace local`

Direcciones que solo valen en la red local y que el equipo se pone solo: `169.254.x.x` en IPv4 (señal de que DHCP falló) y `fe80::…` en IPv6. Ver [02, paso 5](../../exercises/02-subredes/README.md).

## Rutas y equipos de red

### Tabla de rutas

La lista que consulta un equipo para decidir por dónde envía cada paquete: para cada red de destino, por qué interfaz y a través de qué router. `ip route` la muestra. Ver [01, paso 3](../../exercises/01-tu-maquina/README.md).

### Ruta por defecto

*También:* `rutas por defecto`

La ruta `default` (`0.0.0.0/0`): la que se usa cuando ninguna otra encaja. Si hay varias que encajan, gana la de prefijo más largo. Ver [04, paso 3](../../exercises/04-router/README.md).

### Puerta de enlace

*También:* `gateway`

El router al que un equipo entrega lo que no es de su red: el `via` de su ruta por defecto. Ver [04, paso 3](../../exercises/04-router/README.md).

### Router

*También:* `routers` · `enrutador`

Equipo con interfaces en varias redes que reenvía paquetes de una a otra según su tabla de rutas. Trabaja en la capa 3 y resta 1 al TTL de cada paquete que reenvía. Ver [04 · Router](../../exercises/04-router/README.md).

### Switch

*También:* `switches`

Equipo de capa 2 que une los equipos de una red local. Aprende en qué puerto está cada MAC y envía cada trama solo por ese puerto; el broadcast lo envía por todos. Ver [03, paso 7](../../exercises/03-capa2/README.md).

### Bridge

*También:* `bridges`

Un switch hecho por software dentro del kernel de Linux. Cada red de Podman es un bridge. Ver [00b, paso 3](../../exercises/00b-laboratorio/README.md).

### Veth

*También:* `veth`

Un par de interfaces virtuales unidas como los dos extremos de un cable: lo que entra por una sale por la otra. En el laboratorio, un extremo está dentro del equipo y el otro, en el switch. Ver [03, paso 7](../../exercises/03-capa2/README.md).

### Network namespace

*También:* `netns` · `namespace de red`

Una pila de red aislada dentro de un mismo Linux: sus propias interfaces, IPs, rutas y firewall. Cada equipo del laboratorio tiene la suya. Ver [00 · Conceptos](00-conceptos.md) y, hechos a mano, [12, paso 2](../../exercises/12-red-a-mano/README.md).

### Reenvío IP

*También:* `ip_forward` · `net.ipv4.ip_forward`

El ajuste del kernel que convierte un Linux en router: con `0` (por defecto) descarta los paquetes que no son para él; con `1` los reenvía. Ver [04, paso 4](../../exercises/04-router/README.md).

### DMZ

*Zona desmilitarizada*: la red donde van los servidores que deben ser accesibles desde fuera, separada de la red interna para que, si caen, el atacante no llegue a todo. Ver [04 · Router](../../exercises/04-router/README.md).

## Protocolos

### ARP

*Address Resolution Protocol*: cómo un equipo averigua la MAC que corresponde a una IP de su red. Pregunta a todos por broadcast ("¿quién tiene 10.10.1.20?") y el dueño contesta solo al que preguntó. Ver [03 · Capa 2](../../exercises/03-capa2/README.md).

### Tabla de vecinos

*También:* `caché ARP` · `ip neigh`

Donde un equipo guarda las MAC que ya averiguó con ARP, para no preguntar cada vez. Las entradas caducan (`STALE`) y se vuelven a comprobar. Ver [03, paso 5](../../exercises/03-capa2/README.md).

### ICMP

El protocolo de los mensajes de control de IP: el ping (*echo request* y *echo reply*), "destino inalcanzable", "TTL agotado", *redirect*… Ver [04 · Router](../../exercises/04-router/README.md).

### TTL

*Time to live*: un contador en cada paquete IP (64 al salir de un Linux) que cada router reduce en 1. Si llega a 0, el router descarta el paquete y avisa al origen con ICMP. Evita que un paquete dé vueltas para siempre. En DNS, el TTL de un registro es otra cosa: cuántos segundos se puede guardar en caché ([09, paso 5](../../exercises/09-dns/README.md)). Ver [04, paso 6](../../exercises/04-router/README.md).

### Traceroute

Herramienta que descubre los routers del camino hasta un destino: envía paquetes con TTL 1, 2, 3… y anota quién contesta cada vez que el TTL se agota. Ver [04, paso 7](../../exercises/04-router/README.md).

### Puerto TCP/UDP

*También:* `puertos abiertos` · `puerto abierto` · `puertos TCP` · `puertos UDP`

Número de 0 a 65535 que identifica a qué programa de un equipo va una conexión TCP o UDP: `22` SSH, `53` DNS, `443` HTTPS. Cada puerto abierto es superficie de ataque. Ver [01, paso 6](../../exercises/01-tu-maquina/README.md).

### DNS

El sistema que traduce nombres (`podman.io`) a direcciones IP, y otros datos (alias, servidor de correo…). Usa el puerto 53, sobre todo por UDP. Ver [09 · DNS](../../exercises/09-dns/README.md).

### Resolvedor

*También:* `resolvedores` · `resolvedor DNS`

El servidor DNS al que pregunta un equipo (el de `/etc/resolv.conf`), y que busca la respuesta por él y la guarda en caché. En Ubuntu hay uno local (`127.0.0.53`, de `systemd-resolved`). Ver [09, paso 4](../../exercises/09-dns/README.md).

### NAT

*Network Address Translation*: un router cambia las direcciones de los paquetes al reenviarlos. Lo típico: muchos equipos con IPs privadas salen a internet con la IP pública del router. Ver [07 · NAT](../../exercises/07-nat/README.md).

### DHCP

El protocolo con el que un equipo pide automáticamente su IP, su prefijo, su puerta de enlace y su DNS al conectarse a una red. El servidor escucha en el puerto UDP 67. Ver [08 · DHCP](../../exercises/08-dhcp/README.md).

## Transporte

### MTU

*Maximum Transmission Unit*: el paquete IP más grande que cabe por un enlace, cabeceras incluidas. En Ethernet, 1500 bytes. Ver [05 · ICMP y MTU](../../exercises/05-icmp-mtu/README.md).

### Fragmentación

Partir un paquete IP en trozos para que quepa por un enlace con MTU menor. Hoy casi no se usa: los equipos prefieren averiguar la MTU del camino y enviar paquetes que ya quepan. Ver [05 · Retos](../../exercises/05-icmp-mtu/README.md).

### DF

*Don't Fragment*: un bit de la cabecera IP que prohíbe a los routers fragmentar el paquete. Si no cabe, el router lo descarta y avisa con un ICMP *Frag needed*. Ver [05, paso 4](../../exercises/05-icmp-mtu/README.md).

### PMTUD

*Path MTU Discovery*: cómo averigua un equipo la MTU más pequeña del camino. Envía con DF y, si un router le contesta *Frag needed (mtu = N)*, lo apunta y reduce el tamaño. Si alguien bloquea ese ICMP, aparece un "agujero negro". Ver [05, paso 5](../../exercises/05-icmp-mtu/README.md).

### TCP

*Transmission Control Protocol*: transporte **con conexión**. Antes de enviar datos abre la conexión con un saludo, numera los bytes, confirma lo recibido y reenvía lo perdido. Lo usan la web, SSH o el correo. Ver [06 · TCP y UDP](../../exercises/06-tcp-udp/README.md).

### UDP

*User Datagram Protocol*: transporte **sin conexión**. Envía cada mensaje suelto, sin saludo ni confirmaciones: más simple y rápido, pero sin garantías. Lo usan DNS, DHCP, el vídeo o los juegos. Ver [06, paso 6](../../exercises/06-tcp-udp/README.md).

### Saludo en tres pasos

*También:* `handshake` · `SYN` · `SYN-ACK`

Cómo se abre una conexión TCP: el cliente envía SYN, el servidor responde SYN-ACK y el cliente confirma con ACK. Ver [06, paso 4](../../exercises/06-tcp-udp/README.md).

### RST

*Reset*: el segmento TCP que corta una conexión de golpe. Es lo que contesta un puerto cerrado a un SYN ("Connection refused"). Un puerto filtrado, en cambio, no contesta nada. Ver [06, paso 7](../../exercises/06-tcp-udp/README.md).

### MSS

*Maximum Segment Size*: los datos máximos que caben en un segmento TCP. Cada lado anuncia el suyo en el SYN (MTU menos 40 bytes de cabeceras IP y TCP). Ver [06, paso 4](../../exercises/06-tcp-udp/README.md).

### TIME-WAIT

Estado en el que queda una conexión TCP ya cerrada, durante un minuto, en el lado que cerró primero: así un paquete retrasado de la conexión vieja no se confunde con una nueva. Ver [06, paso 5](../../exercises/06-tcp-udp/README.md).

### Puerto efímero

*También:* `puertos efímeros`

El puerto de origen, alto y al azar, que el sistema elige para cada conexión saliente (`58632`). El servidor escucha en un puerto fijo; el cliente, en uno efímero. Ver [06, paso 5](../../exercises/06-tcp-udp/README.md).

## NAT y firewall

### nftables

*También:* `nft`

El firewall de Linux: tablas con cadenas, enganchadas a un punto del camino del paquete (`input`, `forward`, `output`, `prerouting`, `postrouting`), con reglas que filtran o traducen. Ver [07 · NAT](../../exercises/07-nat/README.md).

### SNAT

*También:* `masquerade`

NAT de origen: el router cambia la IP de **origen** de lo que sale. `masquerade` es la versión que usa automáticamente la IP de la interfaz de salida. Ver [07, paso 4](../../exercises/07-nat/README.md).

### DNAT

NAT de destino: el router cambia la IP de **destino** de lo que entra. Así se publica un servidor interno ("lo que llegue a mi puerto 80, a 10.10.2.10"). Ver [07, paso 6](../../exercises/07-nat/README.md).

### Conntrack

*También:* `conntrack`

La tabla de seguimiento de conexiones del kernel: recuerda cada conexión que atraviesa el equipo y la traducción que se le hizo, para deshacerla en las respuestas. Es también la base de un firewall con estado. Ver [07, paso 5](../../exercises/07-nat/README.md).

### ARP gratuito

Un anuncio ARP que nadie ha pedido: "la `10.10.1.254` está en esta MAC". Sirve para que los vecinos actualicen su caché tras un cambio de equipo o de tarjeta. Ver [07, paso 1](../../exercises/07-nat/README.md).

## Servicios

### DORA

Los cuatro mensajes con los que un equipo consigue IP por DHCP: Discover, Offer, Request y ACK. Ver [08, paso 3](../../exercises/08-dhcp/README.md).

### Préstamo DHCP

*También:* `lease` · `préstamos`

Una IP que el servidor DHCP presta a un equipo durante un tiempo. El cliente debe renovarlo antes de que caduque. El registro de préstamos dice qué MAC tenía cada IP. Ver [08, paso 5](../../exercises/08-dhcp/README.md).

### DHCP falso

*También:* `servidor DHCP falso` · `rogue DHCP`

Un servidor DHCP no autorizado en la red. Si contesta antes que el legítimo, decide la puerta de enlace y el DNS de las víctimas. La defensa es *DHCP snooping* en los switches. Ver [08 · Retos](../../exercises/08-dhcp/README.md).

### Servidor autoritativo

*También:* `autoritativo`

El servidor DNS que tiene los datos de una zona (`oficina.lab`) y responde de ella con la marca `aa`. De lo que no es suyo no responde. Ver [09, paso 1](../../exercises/09-dns/README.md).

### Registro DNS

*También:* `registros DNS`

Cada dato de una zona: A (nombre → IPv4), AAAA (→ IPv6), PTR (IP → nombre), CNAME (alias), MX (servidor de correo), TXT (texto libre). Ver [09, paso 1](../../exercises/09-dns/README.md).

### NXDOMAIN

La respuesta DNS "ese nombre no existe". No es lo mismo que REFUSED ("no te contesto") ni que no recibir respuesta. Ver [09, paso 2](../../exercises/09-dns/README.md).

### HTTP

*HyperText Transfer Protocol*: el protocolo de la web. El cliente envía un método (`GET`, `POST`), una ruta y cabeceras; el servidor responde con un código de estado (`200`, `404`…), cabeceras y un cuerpo. En HTTP/1.1, todo es texto. Ver [10 · HTTP y TLS](../../exercises/10-http-tls/README.md).

### TLS

*Transport Layer Security*: la capa que cifra una conexión TCP y comprueba la identidad del servidor con un certificado. HTTP sobre TLS es HTTPS, en el puerto 443. Ver [10, paso 5](../../exercises/10-http-tls/README.md).

### HTTPS

HTTP dentro de una conexión TLS, en el puerto 443. Protege el contenido (ruta, cabeceras, datos), pero no los metadatos: IPs, tamaños y el nombre del sitio. Ver [10, paso 7](../../exercises/10-http-tls/README.md).

### Certificado

*También:* `certificados` · `certificado autofirmado`

Documento que une una clave pública a unos nombres (los del SAN), con fechas de validez y firmado por una CA o por sí mismo (autofirmado). El cliente comprueba la firma, las fechas y el nombre. Ver [10, paso 4](../../exercises/10-http-tls/README.md).

### CA

*También:* `autoridad de certificación` · `autoridades de certificación`

Quien firma certificados. Los sistemas traen una lista de CA de confianza; un certificado firmado por una de ellas vale para todos. Ver [10 · Retos](../../exercises/10-http-tls/README.md).

### SNI

*Server Name Indication*: el nombre del sitio que el cliente envía, en claro, al empezar TLS, para que el servidor sepa qué certificado presentar. Ver [10, paso 7](../../exercises/10-http-tls/README.md).

## IPv6, VLANs y enrutamiento

### Neighbor Discovery

*También:* `ND` · `NDP`

El ARP de IPv6, hecho con mensajes ICMPv6: un equipo pregunta por una dirección (*Neighbor Solicitation*) y el dueño contesta con su MAC (*Neighbor Advertisement*). También lo usa para comprobar que nadie más tiene su dirección (DAD). Ver [11, paso 2](../../exercises/11-ipv6/README.md).

### Anuncio de router

*También:* `RA` · `Router Advertisement`

Mensaje ICMPv6 (tipo 134) con el que un router dice «estoy aquí, y esta red usa este prefijo». Con él los equipos aprenden su ruta por defecto y construyen su dirección. Uno falso desvía el tráfico, como un DHCP falso. Ver [11, paso 4](../../exercises/11-ipv6/README.md).

### SLAAC

*Stateless Address Autoconfiguration*: el equipo construye su propia dirección IPv6 con el prefijo del anuncio de router y un identificador propio, sin servidor que lleve la cuenta. Ver [11, paso 4](../../exercises/11-ipv6/README.md).

### Doble pila

*También:* `dual stack`

Equipos y routers con IPv4 e IPv6 a la vez, cada una con sus direcciones y sus rutas. Es como conviven las dos versiones hoy. Ver [11, paso 5](../../exercises/11-ipv6/README.md).

### VLAN

*También:* `VLANs`

Una red de capa 2 separada dentro del mismo switch: los puertos de la VLAN 10 no ven a los de la VLAN 20, como si fueran dos switches. Para pasar de una a otra hace falta un router. Ver [12, paso 4](../../exercises/12-red-a-mano/README.md).

### Trunk

*También:* `802.1Q` · `puerto trunk`

Un puerto que lleva varias VLAN por el mismo cable, marcando cada trama con una etiqueta 802.1Q (el número de VLAN). Los puertos *de acceso*, en cambio, llevan una sola y sin etiqueta. Ver [12, paso 5](../../exercises/12-red-a-mano/README.md).

### Router-on-a-stick

Un router con un único cable al switch, en modo trunk, y una subinterfaz por VLAN (`eth0.10`, `eth0.20`). Enruta entre VLANs sin necesitar una interfaz física por cada una. Ver [12, paso 5](../../exercises/12-red-a-mano/README.md).

### Enrutamiento dinámico

Los routers se cuentan entre ellos qué redes tienen y calculan sus rutas solos, en vez de escribirlas a mano (*rutas estáticas*). Si un enlace cae, recalculan. Ver [13, paso 2](../../exercises/13-ospf/README.md).

### OSPF

*Open Shortest Path First*: el protocolo de enrutamiento dinámico más usado dentro de una organización. Cada router conoce el mapa entero de la red y elige el camino de menor **coste**. Ver [13, paso 3](../../exercises/13-ospf/README.md).

### FRR

*También:* `FRRouting`

Software libre de enrutamiento para Linux (OSPF, BGP y otros). Se configura con `vtysh`, con una sintaxis parecida a la de los routers comerciales. Ver [13, paso 3](../../exercises/13-ospf/README.md).

### Coste OSPF

*También:* `coste`

El precio que OSPF le pone a cada enlace. Una ruta cuesta la suma de sus enlaces, y gana la más barata. Así se marca un enlace como principal (coste bajo) y otro como respaldo (coste alto). Ver [13, paso 3](../../exercises/13-ospf/README.md).

### Adyacencia

*También:* `vecino OSPF` · `Full`

Dos routers OSPF que se saludan (*hello*) y han intercambiado su mapa de la red. En `show ip ospf neighbor` aparecen en estado `Full`. Si dejan de llegar saludos durante el *dead interval*, el vecino se da por caído. Ver [13, paso 4](../../exercises/13-ospf/README.md).

### Reconvergencia

*También:* `convergencia`

El tiempo que tarda la red en recalcular sus rutas tras un cambio, como un enlace que cae. Mientras dura, se pierden paquetes. Ver [13, paso 6](../../exercises/13-ospf/README.md).

## Rendimiento y diagnóstico

### Latencia

Cuánto tarda un paquete en ir y volver (RTT). La mide `ping`. Depende de la distancia y de las colas por las que pasa, no del ancho de banda. Ver [14, paso 1](../../exercises/14-diagnostico/README.md).

### Caudal

*También:* `throughput`

Cuántos datos por segundo pasan de verdad de un extremo a otro. Lo mide `iperf3`. Nunca supera el ancho de banda del enlace más lento, y con pérdida y latencia TCP se queda muy por debajo. Ver [14, paso 1](../../exercises/14-diagnostico/README.md).

### Jitter

Cuánto varía la latencia de un paquete a otro. Para descargar da igual, pero estropea una llamada o un vídeo en directo. `iperf3 -u` lo mide. Ver [14, paso 3](../../exercises/14-diagnostico/README.md).

### Netem

*También:* `tc netem`

Una cola de `tc` que imita una WAN: añade retardo, limita el ancho de banda y pierde o desordena paquetes a propósito. Sirve para probar cómo responde una aplicación a una red mala. Ver [14, paso 2](../../exercises/14-diagnostico/README.md).

### Línea base

Las medidas de un enlace en condiciones normales (latencia, caudal, pérdida). Sin ellas no se sabe qué es «lento» ni qué es «raro». Ver [14, paso 1](../../exercises/14-diagnostico/README.md).

### Matriz de conectividad

La lista de quién tiene que llegar a quién (y quién no), servicio a servicio. Es la forma de especificar y comprobar una red: le importa que el tráfico llegue, no por dónde va. Ver [15 · Reto](../../exercises/15-reto-sede2/README.md).

## Captura de tráfico

### tcpdump

Captura los paquetes que pasan por una interfaz y los muestra o los guarda en un archivo pcap. `-n` no traduce direcciones, `-e` muestra las MAC y `-v` las cabeceras completas. Ver [03, paso 6](../../exercises/03-capa2/README.md).

### Pcap

*También:* `.pcap` · `pcap`

El formato estándar de los archivos de captura. Lo leen `tcpdump -r`, `tshark` y Wireshark. Ver [03, paso 6](../../exercises/03-capa2/README.md).

### BPF

*Berkeley Packet Filter*: el lenguaje de los filtros de captura (`arp`, `icmp`, `host 10.10.1.20`, `port 53`). El kernel lo aplica antes de copiar nada, así que filtrar es barato. Ver [03, paso 6](../../exercises/03-capa2/README.md).
