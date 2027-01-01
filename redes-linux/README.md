# 🌐 Redes Linux

Laboratorio práctico para aprender **redes** de las bases a temas avanzados: capas, direcciones y subredes, ARP, rutas y routers, NAT, DHCP, DNS, IPv6, VLANs, OSPF y diagnóstico. Construyes la red de una oficina, equipo a equipo, con contenedores que hacen de PCs, routers y servidores. Basta con saber moverte en la terminal.

Es el primero de una serie de dos: después viene **Seguridad de redes** (firewalls, segmentación, ataques y detección), que parte de la red que montas aquí.

Cada ejercicio trae:

- 📖 **Guía paso a paso** con el comando exacto, la salida que deberías ver y por qué.
- ✅ **`check.sh`** que verifica tu red (y te da pistas si algo no encaja).
- 🧩 **Retos** para practicar sin guía, con **soluciones** en `solution/`.
- 🛡️ **Notas de seguridad**: qué puede salir mal en cada pieza de la red.

## Requisitos

- **Linux** (probado en Ubuntu 26.04). En macOS o Windows, ver la [guía del facilitador](docs/md/facilitador.md#si-alguien-no-tiene-linux).
- **Podman 4 o posterior en modo rootless**, con el backend de red `netavark` (el de serie desde Podman 4; probado con 5.7).
- `python3` e `iproute2` (el comando `ip`), que ya vienen en casi todas las distros.
- Unos **200 MB** de disco para la imagen de los equipos, e **internet solo para construirla** (ejercicio 00b). Después, el taller funciona sin red.
- **No hace falta `sudo`**, y el taller **no toca la red de tu máquina**: todo pasa dentro de contenedores y redes aisladas.

`bash scripts/doctor.sh` lo comprueba todo.

## Empieza aquí

```console
$ cd redes-linux
$ bash scripts/doctor.sh        # ¿está lista tu máquina?
$ xdg-open docs/index.html      # guía visual en el navegador
```

La guía HTML (`docs/`) tiene diagramas, botones para copiar comandos, el glosario en cada término y una checklist que guarda tu progreso en el navegador. Las mismas guías se leen en Markdown en cada carpeta de `exercises/`.

## Ruta de aprendizaje

### Bloque 1 · Fundamentos ✅

| # | Módulo | Aprenderás | Tiempo |
|---|---|---|---|
| 00 | [Conceptos](docs/md/00-conceptos.md) | Capas OSI y TCP/IP, encapsulación, MAC/IP/puerto, cómo viaja un paquete | 15 min |
| 00b | [El laboratorio](exercises/00b-laboratorio/README.md) | Construir la imagen, crear switches y equipos, entrar en ellos | 20 min |
| 01 | [Tu máquina en la red](exercises/01-tu-maquina/README.md) | Interfaces, IPs, rutas, vecinos, puertos abiertos y DNS de tu equipo | 25 min |
| 02 | [Direcciones y subredes](exercises/02-subredes/README.md) | Prefijos, red y broadcast, rangos especiales, dividir en subredes | 35 min |
| 03 | [Capa 2: dos equipos en un switch](exercises/03-capa2/README.md) | ARP, tabla de vecinos, `tcpdump`, qué hace un switch | 35 min |
| 04 | [Capa 3: un router entre dos redes](exercises/04-router/README.md) | Rutas, `ip_forward`, TTL, `traceroute`, ida y vuelta | 40 min |

### Bloque 2 · Transporte y servicios ✅

La oficina del bloque 1 crece: una salida a internet simulada, y los servicios que hacen que una red funcione sola.

| # | Módulo | Aprenderás | Tiempo |
|---|---|---|---|
| 05 | [ICMP y MTU](exercises/05-icmp-mtu/README.md) | Mensajes de error de ICMP, `mtr` y `tracepath`, MTU, PMTUD y agujeros negros | 30 min |
| 06 | [TCP y UDP](exercises/06-tcp-udp/README.md) | Puertos y servicios, saludo en tres pasos, RST, TIME-WAIT, cerrado frente a filtrado | 35 min |
| 07 | [NAT: salir a internet](exercises/07-nat/README.md) | `nftables`, masquerade, `conntrack`, publicar un servicio con DNAT, por qué NAT no es un firewall | 40 min |
| 08 | [DHCP](exercises/08-dhcp/README.md) | Servidor `dnsmasq`, el DORA, préstamos, reservas y un servidor DHCP falso | 30 min |
| 09 | [DNS](exercises/09-dns/README.md) | Zona propia, autoritativo frente a resolvedor, `dig`, tipos de registro, caché y TTL | 40 min |
| 10 | [HTTP y TLS](exercises/10-http-tls/README.md) | HTTP por dentro y a mano, lo que se ve en claro, certificados, HTTPS y una CA propia | 40 min |

### Bloque 3 · Avanzado ✅

| # | Módulo | Aprenderás | Tiempo |
|---|---|---|---|
| 11 | [IPv6](exercises/11-ipv6/README.md) | Enlace local, Neighbor Discovery, anuncios de router, SLAAC, doble pila y anuncios falsos | 40 min |
| 12 | [La red a mano](exercises/12-red-a-mano/README.md) | Namespaces de red, pares veth y bridges (lo que Podman hace por debajo), VLANs, trunk 802.1Q y router-on-a-stick | 45 min |
| 13 | [OSPF](exercises/13-ospf/README.md) | Enrutamiento dinámico con FRR, vecinos y costes, dos enlaces entre sedes, caída y reconvergencia | 40 min |
| 14 | [Rendimiento y diagnóstico](exercises/14-diagnostico/README.md) | Latencia y caudal con `ping` e `iperf3`, una WAN con `tc netem`, cómo hunde la pérdida a TCP, y cinco averías resueltas capa por capa | 45 min |

### Bloque 4 · Reto final ✅

| # | Módulo | Aprenderás | Tiempo |
|---|---|---|---|
| 15 | [Reto: monta la sede 2](exercises/15-reto-sede2/README.md) | Montar sin guía una sede completa (OSPF, DHCP, DNS y NAT) a partir de una especificación, y comprobarla con una matriz de conectividad | 60 min |

Referencia: [cheat sheet de comandos](docs/md/cheatsheet.md) · [glosario](docs/md/glosario.md) · [problemas frecuentes](docs/md/troubleshooting.md) · [guía del facilitador](docs/md/facilitador.md)

## Estructura

```text
redes-linux/
├── README.md               ← estás aquí
├── workshop.toml           ← configuración para las herramientas de _shared/
├── rl-net/Containerfile    ← la imagen de los equipos: Alpine + herramientas de red
├── docs/
│   ├── index.html          ← portada de la guía visual (ábrela en el navegador)
│   ├── *.html              ← una página por módulo (GENERADAS, no editar a mano)
│   ├── md/                 ← conceptos, cheat sheet, glosario, troubleshooting y guía del facilitador
│   └── assets/             ← diagramas SVG y copia de los CSS/JS comunes (_shared/assets)
├── exercises/
│   └── NN-nombre/
│       ├── README.md       ← la guía del ejercicio (fuente de verdad)
│       ├── check.sh        ← verificación automática (--pre: ¿puedo empezar?)
│       └── solution/       ← soluciones de los retos
└── scripts/
    ├── doctor.sh           ← comprueba tu instalación
    ├── red.sh              ← crea un switch (red rl-*)
    ├── equipo.sh           ← crea un equipo (contenedor rl-*) enchufado a una o varias redes
    ├── topologia.sh        ← muestra equipos, interfaces, IPs, rutas y redes
    ├── escenario.sh        ← reconstruye la red tal como queda al final de un ejercicio
    ├── cleanup.sh          ← borra todo lo creado por el taller
    ├── lib.sh              ← funciones de los check.sh
    ├── build-docs.py       ← regenera docs/*.html desde los Markdown (llama a _shared/)
    ├── test-workshop.py    ← ejecuta el taller y sus check.sh (llama a _shared/)
    └── gen-diagrams.py     ← regenera los diagramas SVG
```

## Convenciones

- **Trabaja desde la carpeta `redes-linux/`.** Todos los comandos asumen que estás aquí. Si te pierdes, `pwd`.
- **Fíjate en el prompt.** `$` es tu terminal; `pc1:/#` es que estás **dentro** del equipo `pc1` (sales con `exit`). Los comandos de red (`ip`, `ping`, `tcpdump`…) se ejecutan siempre en los equipos, nunca en tu máquina (salvo en el ejercicio 01, que solo lee).
- **Tu salida no será idéntica.** Las MAC, los tiempos y los números de interfaz (`eth0@if4`) cambian de una máquina a otra; las IPs del laboratorio, no. Fíjate en la *forma* de la salida.
- **Todo lo del taller empieza por `rl-`:** equipos (`rl-pc1`), redes (`rl-lan`) e imagen (`localhost/rl-net:1`). Así `scripts/cleanup.sh` borra solo lo del taller:

  ```console
  $ bash scripts/cleanup.sh            # pregunta antes de borrar
  $ bash scripts/cleanup.sh -y --images
  ```

- **Direcciones del laboratorio:** LAN `10.10.1.0/24` (`pc1` .10, `pc2` .20, el resto por DHCP de la .100 a la .150), DMZ `10.10.2.0/24` (`srv` .10) y el router en la `.254` de cada red. La internet simulada es `198.51.100.0/24` (router .2, `web` .80): un rango reservado para documentación, que no existe en la internet real.
- **Si reinicias**, los equipos pierden su configuración: `bash scripts/escenario.sh NN` (del `03` al `11`) la reconstruye tal como queda al final del ejercicio `NN`.
- **Retos con dificultad y pistas.** Cada ejercicio acaba con retos sin guía: ⭐ aplica lo que acabas de ver, ⭐⭐ necesitas una opción nueva (búscala con `--help`), ⭐⭐⭐ combina varias piezas o investiga. Si te atascas, abre **Pista 1** (qué buscar) antes que **Pista 2** (casi la respuesta), y esta antes que la solución.

## Para quien edita el taller

- Las páginas HTML se generan: edita los `.md` y ejecuta `python3 scripts/build-docs.py`.
- Diagramas: edita `scripts/gen-diagrams.py` y ejecuta `python3 scripts/gen-diagrams.py docs/assets/diagrams`.
- Prueba de punta a punta: `python3 scripts/test-workshop.py --yes`. Es segura en tu máquina: solo crea `rl-*` y no usa `sudo`. Con `--dry-run` enseña lo que haría sin ejecutar nada.
- Las salidas de los ejercicios son **reales**: si cambias un paso, ejecútalo y copia lo que salga. En el 01, usa valores de ejemplo, nunca los de tu máquina.
