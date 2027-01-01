# 00 · Conceptos: el mapa antes de empezar

> **Objetivo:** tener el mapa mental de cómo viaja un dato por una red: las capas, las direcciones de cada una y qué hace cada equipo con un paquete. No hace falta memorizarlo: vuelve aquí cuando un ejercicio te lleve a una capa nueva.

**Tiempo:** 15 min de lectura · Sin comandos obligatorios

## Las capas

Enviar un dato por una red es un problema demasiado grande para resolverlo de una vez, así que se parte en **capas**. Cada capa resuelve una parte, usa la de abajo y no necesita saber cómo funciona por dentro.

Hay dos modelos. **TCP/IP** es el que funciona de verdad en internet, con 4 capas. El **modelo OSI** tiene 7 y es el que se usa para *hablar* de redes: cuando alguien dice "un switch de capa 2" o "un firewall de capa 7", está contando capas OSI.

| Capa OSI | Capa TCP/IP | Qué resuelve | Identificador | Protocolos | En el taller |
|---|---|---|---|---|---|
| 7 Aplicación (con la 5 y la 6) | Aplicación | Lo que quieres hacer: una web, un nombre, un correo | Nombres, URLs | HTTP, DNS, DHCP, TLS, SSH | `dig`, `curl` (bloque 2) |
| 4 Transporte | Transporte | Qué programa de cada equipo habla, y si hace falta fiabilidad | Puerto | TCP, UDP | `ss`, `nc` ([01](../../exercises/01-tu-maquina/README.md), bloque 2) |
| 3 Red | Internet | Llegar de un equipo a otro, aunque estén en redes distintas | Dirección IP | IPv4, IPv6, ICMP | `ip addr`, `ip route`, `ping`, `traceroute` ([02](../../exercises/02-subredes/README.md), [04](../../exercises/04-router/README.md)) |
| 2 Enlace | Acceso a la red | Llegar de un equipo a otro **del mismo switch** | Dirección MAC | Ethernet, WiFi, ARP | `ip link`, `ip neigh`, `tcpdump -e` ([03](../../exercises/03-capa2/README.md)) |
| 1 Física | Acceso a la red | Bits por un cable o por el aire | – | – | En el laboratorio, cables virtuales |

> 💡 **Tip:** las capas 5 (sesión) y 6 (presentación) del modelo OSI casi nunca se nombran: en la práctica, su trabajo lo hace la aplicación o TLS.

## Encapsulación

Al **enviar**, cada capa pone su **cabecera** delante de lo que le da la capa de arriba, como un sobre dentro de otro. Al **recibir**, cada capa quita la suya y pasa el resto hacia arriba.

![Encapsulación: datos, después cabecera TCP con los puertos, después cabecera IP con las direcciones y por último cabecera Ethernet con las MACs](../assets/diagrams/capas.svg)

Cada capa tiene su nombre para lo que viaja: en la de enlace son **tramas**, en la de red **paquetes** y en la de transporte **segmentos** (TCP) o **datagramas** (UDP). En el día a día se dice "paquete" para todo.

Cuando captures con `tcpdump` verás estos sobres. Con `-e` enseña también la cabecera Ethernet (aquí, una sola línea partida en dos):

```text
6a:0e:8e:04:2a:b5 > 1a:42:f2:77:52:94, ethertype IPv4 (0x0800), length 98:
    10.10.1.10 > 10.10.1.20: ICMP echo request, id 1110, seq 1, length 64
```

- **Ethernet:** MAC de origen `>` MAC de destino, y qué lleva dentro (`ethertype IPv4`: un paquete IP).
- **IP:** dirección de origen `>` dirección de destino.
- **Dentro del paquete IP:** un mensaje ICMP, el de `ping`.

## Tres direcciones, tres preguntas

| Dirección | Ejemplo | Responde a | Quién la pone | Alcance |
|---|---|---|---|---|
| **MAC** | `0e:c0:13:58:68:38` | ¿Qué tarjeta, dentro de este switch? | El fabricante (o el sistema, en las virtuales) | Solo la red local: no cruza routers |
| **IP** | `10.10.1.20/24` | ¿Qué equipo, en qué red? | Tú, o un servidor DHCP | De extremo a extremo |
| **Puerto** | `80`, `443`, `53` | ¿Qué programa, dentro del equipo? | El programa que escucha (servidor) o el sistema (cliente) | Dentro del equipo |

Una conexión queda identificada por cinco datos: protocolo, IP y puerto de origen, IP y puerto de destino. Es lo que verás en cada línea de `ss` y lo que miran los firewalls para decidir.

## Cómo viaja un paquete

Cada equipo decide **solo** con su tabla de rutas (`ip route`). Lo primero que mira es si el destino está en su red:

**1. El destino está en su red** (lo dice el prefijo: [ejercicio 02](../../exercises/02-subredes/README.md)). Se lo entrega directamente. Para eso necesita la MAC del destino y, si no la tiene en su tabla de vecinos, la pregunta a todos con **ARP**: "¿quién tiene `10.10.1.20`?". Lo ves en el [ejercicio 03](../../exercises/03-capa2/README.md).

**2. El destino está en otra red.** Se lo entrega a un router (su **puerta de enlace**), es decir, a la **MAC del router**, pero con la **IP del destino final**. El router hace lo mismo con su propia tabla de rutas, y así salto a salto. Lo ves en el [ejercicio 04](../../exercises/04-router/README.md).

**3. No hay ninguna ruta que encaje.** El equipo ni siquiera lo envía: *Network unreachable*.

Consecuencia importante: **en cada salto cambian las MAC, pero las IP no** (salvo que haya NAT por medio, bloque 2). Y cada router resta 1 al TTL del paquete. Si llega a 0, lo descarta.

```text
pc1 ──────────────────► router ──────────────────► srv
    MAC pc1 → MAC router        MAC router → MAC srv      ← cambian en cada salto
    10.10.1.10 → 10.10.2.10     10.10.1.10 → 10.10.2.10   ← no cambian
    TTL 64                      TTL 63                    ← baja 1 por router
```

Toda comunicación necesita **ida y vuelta**: que el destino también tenga una ruta hacia el origen. Muchos de los problemas de red que vas a ver son una vuelta que falta.

## Cómo es el laboratorio

![El laboratorio: cada equipo es un contenedor con su propia pila de red; cada red rl-* es un switch sin salida; la red de tu máquina no se toca](../assets/diagrams/laboratorio.svg)

- Cada **equipo** (PC, router, servidor) es un contenedor de Podman con su propia pila de red: sus interfaces, IPs, rutas y firewall, como un ordenador independiente.
- Cada **red** `rl-*` es un switch virtual (un *bridge* de Linux) sin IP, sin DNS y sin salida a internet. Solo une a los equipos que enchufes en él.
- Cada **cable** es una interfaz virtual (*veth*): un extremo dentro del equipo (`eth0`, `lan`, `dmz`…) y el otro enchufado al switch.
- **Tu máquina** se queda fuera: nada de lo que hagas en el laboratorio cambia su red, y no hace falta `sudo`.

El [ejercicio 00b](../../exercises/00b-laboratorio/README.md) lo monta paso a paso.

## Esto, en seguridad

Cada pieza de red tiene su ataque y su defensa. No hace falta que lo domines ahora: el taller de **Seguridad de redes** (el siguiente de la serie) trabaja cada fila.

| Pieza | Qué puede salir mal | Qué se hace |
|---|---|---|
| ARP | Cualquiera de la red puede contestar "esa IP soy yo" (*ARP spoofing*) y ponerse en medio | Inspección ARP en el switch, entradas fijas en equipos críticos, detección con un IDS |
| Switch | Un switch no reparte el tráfico ajeno, así que espiar exige engañarlo (ARP spoofing, inundar su tabla de MACs) | Seguridad de puerto, VLANs, puertos espejo solo para el IDS |
| Redes y rutas | Una red plana deja que un equipo infectado llegue a todo | Segmentar: LAN, DMZ, servidores, cada una detrás de un firewall |
| ICMP | *Redirects* falsos desvían tráfico; `traceroute` revela la topología interna | `accept_redirects=0`; filtrar ICMP con criterio (no todo: hay mensajes que la red necesita) |
| Puertos | Cada puerto abierto es una puerta: la **superficie de ataque** | Revisar con `ss` qué escucha y por qué; cerrar lo que sobra |
| NAT | Oculta las direcciones internas, pero **no es un firewall** | Un firewall de verdad con política por defecto "denegar" |
| DHCP | Un servidor DHCP falso da a las víctimas una puerta de enlace o un DNS del atacante | *DHCP snooping* en los switches |
| DNS | Respuestas falsas, y túneles que sacan datos disfrazados de consultas | DNSSEC, resolvedores controlados, vigilar consultas raras |

## Las palabras

Los términos del taller están en el [glosario](glosario.md). En la guía HTML, la primera vez que aparece uno en cada página está subrayado con puntos: pasa el ratón por encima o tócalo para ver la definición.
