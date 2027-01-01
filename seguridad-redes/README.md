# 🛡️ Seguridad de redes

Laboratorio práctico de **seguridad de redes** con Linux: reconocimiento con `nmap`, firewalls con `nftables`, SSH, TLS, VPN, IDS y análisis de tráfico. Retomas la oficina que montaste en **Redes Linux**, la miras como lo haría un atacante y después la endureces pieza a pieza.

Es el segundo de una serie de dos: **requisito, [Redes Linux](../redes-linux/README.md)** (al menos hasta el ejercicio 10). Este taller no vuelve a explicar `ip`, NAT ni `nft` básico.

> ⚖️ **Todo escaneo o ataque se hace solo contra tu laboratorio** (los contenedores `rl-*` de tu máquina). Lee [Ética y ley](docs/md/00-conceptos.md#ética-y-ley) antes de empezar.

Cada ejercicio trae:

- 📖 **Guía paso a paso** con el comando exacto, la salida que deberías ver y por qué.
- ✅ **`check.sh`** que verifica tu laboratorio (y te da pistas si algo no encaja).
- 🧩 **Retos** para practicar sin guía, con **soluciones** en `solution/`.

## Requisitos

- Lo mismo que Redes Linux: **Linux**, **Podman 4 o posterior en modo rootless** con `netavark`, y `python3`. **No hace falta `sudo`**, y el taller no toca la red de tu máquina.
- La imagen de Redes Linux, `localhost/rl-net:1`, construida.
- Unos **400 MB** de disco para la imagen de este taller, e **internet solo para construirla** (ejercicio 01). Después, funciona sin red.

`bash scripts/doctor.sh` lo comprueba todo.

## Empieza aquí

```console
$ cd seguridad-redes
$ bash scripts/doctor.sh        # ¿está lista tu máquina?
$ xdg-open docs/index.html      # guía visual en el navegador
```

## Ruta de aprendizaje

| # | Módulo | Aprenderás | Tiempo |
|---|---|---|---|
| 00 | [Conceptos](docs/md/00-conceptos.md) | Tríada CIA, superficie de ataque, defensa en profundidad, MITRE ATT&CK, ética y ley | 15 min |
| 01 | [Reconocimiento](exercises/01-reconocimiento/README.md) | Qué ve un atacante desde fuera y desde dentro: `nmap`, estados de los puertos, versiones, certificados y cómo se ve un escaneo | 40 min |
| 02 | [Firewall de host](exercises/02-firewall-host/README.md) | `nftables` con estado y política *drop*, logs por NFLOG, qué cambia para el atacante, guardar las reglas | 40 min |
| 03 | [Firewall perimetral por zonas](exercises/03-firewall-zonas/README.md) | La cadena `forward`, una matriz de zonas (LAN, DMZ, internet) con un mapa de `nftables`, movimiento lateral, `ct status dnat` y su equivalente en FortiGate | 45 min |
| 04 | [Publicar servicios con DNAT](exercises/04-dnat/README.md) | DNAT que solo publica la IP pública, publicar otro puerto, conntrack (dirección original y de respuesta), hairpin NAT y la VIP de FortiGate | 40 min |
| 05 | [conntrack, límites de tasa y logs](exercises/05-conntrack/README.md) | La tabla de conexiones del firewall, contadores, log con límite, límite de conexiones por IP y lista de bloqueo | 55 min |
| 06 | [SSH a fondo](exercises/06-ssh/README.md) | Fuerza bruta contra contraseñas, claves, huellas del servidor, endurecer `sshd`, túneles y bastión con `ssh -J` | 70 min |
| 07 | [TLS y PKI](exercises/07-tls-pki/README.md) | Una CA propia, certificados de servidor firmados por ella, confiar en la CA y mTLS con certificado de cliente | 50 min |
| 08 | [VPN con WireGuard](exercises/08-vpn-wireguard/README.md) | Acceso remoto por un túnel en lugar de publicar el SSH, y un túnel entre la oficina y una segunda sede | 70 min |
| 09 | [IPsec entre sedes](exercises/09-ipsec/README.md) | El túnel entre sedes con strongSwan: IKE y ESP, qué se negocia y cómo falla cuando no coincide | 60 min |
| 10 | [Proxy y proxy inverso](exercises/10-proxy/README.md) | Squid para la navegación de la LAN (registro y bloqueo, y qué ve con HTTPS) y nginx delante de la web | 55 min |
| 11 | [IDS con Suricata](exercises/11-ids/README.md) | Alertas y registros de Suricata, reglas propias y ajustar el ruido | 45 min |
| 12 | [Análisis de tráfico con tshark](exercises/12-analisis-trafico/README.md) | Encontrar en una captura un escaneo, una fuerza bruta, datos sacados por DNS y una baliza | 45 min |
| 13 | [Fallos en la LAN](exercises/13-fallos-lan/README.md) | Una IP duplicada y un servidor DHCP no autorizado: diagnosticarlos con `arping`, la tabla ARP y `nmap`, frenarlos en el equipo y en el switch (inspección ARP y DHCP snooping) y quitar la causa | 45 min |
| 14 | [Segmentación y zero trust](exercises/14-zero-trust/README.md) | Hasta dónde llega un equipo comprometido: firewall en cada equipo (este-oeste), SSH solo para quien administra y el panel por certificado en lugar de por IP | 40 min |
| 15 | [Reto: un administrador en la sede 2](exercises/15-reto-sede2/README.md) | Dar de alta sin guía a un administrador en la sede 2 (firewall de `router2`, proxy, SSH, certificado, `@admins`, una regla de Suricata y una captura como evidencia) sin romper nada de lo anterior | 75 min |

Referencia: [cheat sheet de comandos](docs/md/cheatsheet.md) · [glosario](docs/md/glosario.md) · [problemas frecuentes](docs/md/troubleshooting.md) · [guía del facilitador](docs/md/facilitador.md)

## Estructura

```text
seguridad-redes/
├── README.md               ← estás aquí
├── workshop.toml           ← configuración para las herramientas de _shared/
├── rl-sec/Containerfile    ← la imagen de los equipos: rl-net + herramientas de seguridad
├── docs/                   ← guía visual (los .html se GENERAN desde los Markdown)
├── exercises/
│   └── NN-nombre/
│       ├── README.md       ← la guía del ejercicio (fuente de verdad)
│       ├── check.sh        ← verificación automática (--pre: ¿puedo empezar?)
│       └── solution/       ← soluciones de los retos
└── scripts/
    ├── doctor.sh           ← comprueba tu instalación
    ├── escenario.sh        ← reconstruye la oficina tal como queda al final de un ejercicio
    ├── red.sh, equipo.sh, topologia.sh, cleanup.sh  ← los de Redes Linux, con la imagen rl-sec
    ├── lib.sh              ← funciones de los check.sh (las de Redes Linux y las propias)
    ├── build-docs.py       ← regenera docs/*.html (llama a _shared/)
    ├── test-workshop.py    ← ejecuta el taller y sus check.sh (llama a _shared/)
    └── gen-diagrams.py     ← regenera los diagramas SVG
```

## Convenciones

- **Trabaja desde la carpeta `seguridad-redes/`.** Todos los comandos asumen que estás aquí.
- **El laboratorio es el de Redes Linux:** los mismos equipos (`rl-pc1`, `rl-router`…), redes y direcciones, más `atacante` (`198.51.100.66`) en la internet simulada. `scripts/cleanup.sh` borra lo de los dos talleres.
- **Fíjate en el prompt.** `$` es tu terminal; `pc3:/#` es que estás **dentro** del equipo `pc3` (sales con `exit`).
- **Tu salida no será idéntica.** Las MAC, los tiempos y la IP de `pc3` (la toma por DHCP) cambian de una máquina a otra. Fíjate en la *forma* de la salida.
- **Si reinicias**, `bash scripts/escenario.sh NN` reconstruye la oficina tal como queda al final del ejercicio `NN` (`oficina` es el punto de partida del 01).
- **Retos con dificultad y pistas**, como en Redes Linux: ⭐ aplica lo visto, ⭐⭐ una opción nueva, ⭐⭐⭐ combina o investiga.

## Para quien edita el taller

- Las páginas HTML se generan: edita los `.md` y ejecuta `python3 scripts/build-docs.py`.
- Diagramas: edita `scripts/gen-diagrams.py` y ejecuta `python3 scripts/gen-diagrams.py docs/assets/diagrams`. Revísalos renderizados (los textos no se recortan solos).
- Prueba de punta a punta: `python3 scripts/test-workshop.py --yes`. Es segura en tu máquina: solo crea `rl-*` y no usa `sudo`.
- Las salidas de los ejercicios son **reales**: si cambias un paso, ejecútalo y copia lo que salga.
