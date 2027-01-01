# 12 · Análisis de tráfico con tshark

> **Objetivo:** capturar un minuto de tráfico de la oficina en el que pasa algo, y encontrarlo **sin saber qué buscas**: un escaneo, una fuerza bruta, datos que salen escondidos en el DNS y un equipo que «llama a casa» cada pocos segundos. Con `tshark`, la versión de terminal de Wireshark.

![Un minuto de tráfico capturado en el router, por la wan y la lan a la vez, en /tmp/oficina.pcapng. Dentro hay cuatro cosas raras mezcladas con la navegación normal de pc1: el atacante escanea 1000 puertos de la IP pública; pc3 abre 15 conexiones SSH seguidas contra srv; pc2 saca un archivo troceado en consultas DNS a cdn-fotos.example; y pc2 pide la misma URL por el proxy cada 5 segundos exactos. Suricata solo avisa del escaneo](../../docs/assets/diagrams/analisis-trafico.svg)

Sigues con la red del 11, con Suricata en marcha. En el 11 viste que un IDS solo avisa de lo que se parece a sus firmas. El resto queda en las capturas y en los registros, y alguien tiene que ir a buscarlo: es lo que se llama ***threat hunting***, y empieza casi siempre igual, con una captura y unas cuantas preguntas.

`tshark` lee lo mismo que Wireshark y entiende los mismos protocolos y filtros, pero en la terminal: se puede usar en un servidor sin pantalla y combinar con `sort`, `uniq` o `awk`. Viene en la imagen de Redes Linux.

## Antes de empezar

```console
$ bash exercises/12-analisis-trafico/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 11` reconstruye la red con Suricata.

## Pasos

### Paso 1 — Un minuto de la oficina

[`trafico.sh`](trafico.sh) pone a los equipos a hacer cosas durante un minuto: navegar, resolver nombres… y algo más. **No lo leas todavía**: la gracia está en encontrarlo en la captura. Vacía antes el registro de Suricata para ver al final qué avisó de todo esto, lanza el tráfico y captura justo después, en el router, por la `wan` y la `lan` a la vez:

```console
$ podman exec rl-router sh -c ': > /var/log/suricata/fast.log'
$ bash exercises/12-analisis-trafico/trafico.sh
✔ tráfico en marcha durante un minuto: captura ya
$ podman exec rl-router tshark -i wan -i lan -a duration:60 -q -w /tmp/oficina.pcapng
Capturing on 'wan' and 'lan'
2814 packets captured
$ podman exec rl-router capinfos -c -u /tmp/oficina.pcapng
File name:           /tmp/oficina.pcapng
Number of packets:   2814
Capture duration:    50.932786008 seconds
```

```anatomia
podman exec rl-router tshark -i wan -i lan -a duration:60 -q -w /tmp/oficina.pcapng
podman exec rl-router tshark → captura en vivo en el router
-i wan -i lan → dos interfaces a la vez, una a cada lado del firewall
-a duration:60 → condición de parada automática: a los 60 segundos
-q → silencioso: no imprime cada paquete
-w /tmp/oficina.pcapng → guarda la captura; pcapng recuerda de qué interfaz vino cada paquete
```

- **`-a duration:60`** para la captura sola al minuto. Es la forma limpia de parar `tshark` (en Ubuntu, AppArmor no deja mandarle señales dentro del contenedor, como pasaba con `tcpdump`).
- **`-w`** guarda los paquetes sin interpretarlos, en formato **pcapng**, que recuerda por qué interfaz entró cada uno. Desde aquí todo se hace **leyendo el archivo** (`-r`): el tráfico ya pasó, pero la captura se puede mirar todas las veces que haga falta.
- **En `/tmp`**: en Ubuntu, el perfil de AppArmor de `tshark` no le deja leer archivos en `/root`, ni siquiera dentro del contenedor.

Tu número de paquetes será otro; lo que importa es que la captura dure casi un minuto.

### Paso 2 — Primero, el panorama

Antes de mirar paquetes sueltos, dos estadísticas: qué protocolos hay y **quién habla con quién**. `-q` calla la lista de paquetes y `-z` pide el resumen:

```console
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -q -z io,phs

===================================================================
Protocol Hierarchy Statistics
Filter: 

eth                                      frames:2814 bytes:273071
  ipv6                                   frames:6 bytes:420
    icmpv6                               frames:6 bytes:420
  ip                                     frames:2800 bytes:272315
    tcp                                  frames:2770 bytes:268303
      http                               frames:57 bytes:9589
        data-text-lines                  frames:23 bytes:1837
          tcp.segments                   frames:23 bytes:1837
      tcp.segments                       frames:11 bytes:726
        http                             frames:11 bytes:726
          data-text-lines                frames:11 bytes:726
      ssh                                frames:180 bytes:101240
    udp                                  frames:30 bytes:4012
      dns                                frames:30 bytes:4012
  arp                                    frames:8 bytes:336
===================================================================
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -q -z conv,ip
================================================================================
IPv4 Conversations
Filter:<No Filter>
                                               |       <-      | |       ->      | |     Total     |    Relative    |   Duration   |
                                               | Frames  Bytes | | Frames  Bytes | | Frames  Bytes |      Start     |              |
198.51.100.66        <-> 198.51.100.2            1000 54 kB        1002 58 kB        2002 112 kB        4.698798159         0.0348
10.10.1.148          <-> 10.10.2.10               180 56 kB         180 57 kB         360 113 kB       13.701707272         1.2401
198.51.100.2         <-> 198.51.100.80             96 10 kB          96 10 kB         192 20 kB         0.820034782        50.1124
10.10.1.20           <-> 10.10.1.254               71 9164 bytes      93 8292 bytes     164 17 kB         0.819373009        50.1134
10.10.1.10           <-> 10.10.1.254               30 3966 bytes      42 3606 bytes      72 7572 bytes     1.362352269        44.0556
10.10.1.148          <-> 10.10.1.254                5 510 bytes       5 490 bytes      10 1000 bytes     7.493900173        36.0822
================================================================================
```

Ya salen dos cosas raras, sin abrir un solo paquete:

- **`198.51.100.66`** (el atacante del 01) intercambia **2002 paquetes en 0,03 segundos** con la IP pública.
- **`10.10.1.148`**, un equipo de la LAN, habla con `srv` 360 paquetes en poco más de 1 segundo, y casi todo es `ssh` (180 paquetes en la jerarquía).

El resto parece navegación (por el proxy, `10.10.1.254`) y DNS. Parece.

### Paso 3 — El escaneo

Los **filtros de visualización** (`-Y`) son los de Wireshark: campos con nombre (`ip.src`, `tcp.flags.syn`…) y operadores (`==`, `&&`, `contains`). Con `-T fields -e campo` sale solo ese campo, y el resto lo hacen `sort` y `wc`. Un escaneo SYN son muchos SYN sin ACK a puertos distintos:

```console
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -Y 'ip.src == 198.51.100.66 && tcp.flags.syn == 1 && tcp.flags.ack == 0' -T fields -e tcp.dstport | sort -u | wc -l
1000
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -Y 'ip.dst == 198.51.100.66 && tcp.flags.syn == 1 && tcp.flags.ack == 1' -T fields -e tcp.srcport | sort -un
80
443
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -Y 'ip.dst == 198.51.100.66' -T fields -e tcp.flags.str | sort | uniq -c
    998 ·······A·R··
      2 ·······A··S·
```

```anatomia
podman exec rl-router tshark -r /tmp/oficina.pcapng -Y 'ip.src == 198.51.100.66 && tcp.flags.syn == 1 && tcp.flags.ack == 0' -T fields -e tcp.dstport | sort -u | wc -l
tshark -r /tmp/oficina.pcapng → lee la captura guardada
-Y 'ip.src == 198.51.100.66 → filtro de visualización: paquetes cuyo origen es el atacante
&& tcp.flags.syn == 1 && tcp.flags.ack == 0 → y que llevan SYN sin ACK: el primer paquete de cada intento de conexión
-T fields -e tcp.dstport → imprime solo el puerto de destino de cada paquete
| sort -u → ordena y quita repetidos
| wc -l → cuenta las líneas: cuántos puertos distintos probó
```

Mil puertos distintos en 0,03 segundos: no es una persona. Contestaron con **SYN/ACK** (abierto) el 80 y el 443, los del DNAT del 04; los otros 998, con **RST** (cerrado). Es lo mismo que vio el atacante con `nmap`, pero desde tu lado.

### Paso 4 — La fuerza bruta, y de quién es la IP

Las 360 tramas entre `10.10.1.148` y `srv`, por conversaciones TCP:

```console
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -q -z conv,tcp,'tcp.port == 22'
================================================================================
TCP Conversations
Filter:tcp.port == 22
                                                           |       <-      | |       ->      | |     Total     |    Relative    |   Duration   |
                                                           | Frames  Bytes | | Frames  Bytes | | Frames  Bytes |      Start     |              |
10.10.1.148:47730          <-> 10.10.2.10:22                   12 3742 bytes      12 3818 bytes      24 7560 bytes    13.701707272         0.0766
10.10.1.148:47732          <-> 10.10.2.10:22                   12 3742 bytes      12 3810 bytes      24 7552 bytes    13.782841484         0.0784
10.10.1.148:47734          <-> 10.10.2.10:22                   12 3742 bytes      12 3810 bytes      24 7552 bytes    13.865712517         0.0780
10.10.1.148:47738          <-> 10.10.2.10:22                   12 3742 bytes      12 3818 bytes      24 7560 bytes    13.948404755         0.0790
10.10.1.148:47754          <-> 10.10.2.10:22                   12 3742 bytes      12 3818 bytes      24 7560 bytes    14.032665058         0.0767
10.10.1.148:47764          <-> 10.10.2.10:22                   12 3742 bytes      12 3818 bytes      24 7560 bytes    14.114002301         0.0786
10.10.1.148:47772          <-> 10.10.2.10:22                   12 3742 bytes      12 3810 bytes      24 7552 bytes    14.197165855         0.0795
10.10.1.148:47788          <-> 10.10.2.10:22                   12 3742 bytes      12 3818 bytes      24 7560 bytes    14.281012701         0.0795
10.10.1.148:47792          <-> 10.10.2.10:22                   12 3742 bytes      12 3818 bytes      24 7560 bytes    14.365433887         0.0777
10.10.1.148:47798          <-> 10.10.2.10:22                   12 3742 bytes      12 3810 bytes      24 7552 bytes    14.447645492         0.0807
10.10.1.148:47802          <-> 10.10.2.10:22                   12 3742 bytes      12 3818 bytes      24 7560 bytes    14.532647869         0.0764
10.10.1.148:47804          <-> 10.10.2.10:22                   12 3742 bytes      12 3818 bytes      24 7560 bytes    14.613534475         0.0769
10.10.1.148:47814          <-> 10.10.2.10:22                   12 3742 bytes      12 3818 bytes      24 7560 bytes    14.695387056         0.0790
10.10.1.148:47820          <-> 10.10.2.10:22                   12 3742 bytes      12 3818 bytes      24 7560 bytes    14.779367113         0.0798
10.10.1.148:47824          <-> 10.10.2.10:22                   12 3742 bytes      12 3810 bytes      24 7552 bytes    14.863844103         0.0780
198.51.100.66:34439        <-> 198.51.100.2:22                  1 54 bytes        1 58 bytes        2 112 bytes     4.699638167         0.0000
================================================================================
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -Y 'ssh.protocol' -T fields -e ip.src -e ssh.protocol | sort | uniq -c
     15 10.10.1.148	SSH-2.0-OpenSSH_10.0
     15 10.10.2.10	SSH-2.0-OpenSSH_10.0
```

**15 conexiones SSH** en 1,2 segundos, una cada 80 ms, todas del mismo tamaño y de menos de una décima de segundo. Nadie entra así en un servidor: es un programa probando usuarios. SSH va cifrado y no se ve qué usuario ni qué contraseña, pero **la forma** del tráfico basta para saberlo. (La última línea es el escaneo del paso 3 tocando el 22 de la IP pública.)

Como `srv` solo acepta claves desde el 06, cada intento falla en el acto. Aun así, alguien de dentro está probando, y hay que saber **quién**. `10.10.1.148` es del rango del DHCP del router, así que está en sus concesiones, con su MAC:

```console
$ podman exec rl-router cat /var/lib/misc/dnsmasq.leases
1797113283 de:79:90:12:ec:8d 10.10.1.148 * 01:de:79:90:12:ec:8d
$ for e in pc1 pc2 pc3; do echo "$e $(podman exec rl-$e cat /sys/class/net/eth0/address)"; done
pc1 a2:2b:46:6c:a2:02
pc2 02:50:ac:34:2b:5f
pc3 de:79:90:12:ec:8d
```

Es **`pc3`**. En una empresa, este cruce (IP → MAC → equipo → persona) se hace con el DHCP, el inventario y el *switch*. Sin él, una IP no dice nada. Tu IP y tus MAC serán otras: el DHCP reparte las direcciones al arrancar.

### Paso 5 — Datos que salen por el DNS

El DNS casi nunca se bloquea: sin él no funciona nada. Por eso se usa para sacar datos, escondiéndolos en los nombres que se consultan. Las consultas de la LAN:

```console
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -Y 'dns.flags.response == 0 && frame.interface_name == "lan"' -T fields -e ip.src -e dns.qry.name
10.10.1.148	www.ejemplo.org
10.10.1.148	www.ejemplo.org
10.10.1.148	www.ejemplo.org
10.10.1.20	1.666f6c696f2c6e6f6d6272652c74656c65666f6e6f0a312c4c.sync.cdn-fotos.example
10.10.1.20	2.61757261204d656e64657a2c3535352d303130310a322c5065.sync.cdn-fotos.example
10.10.1.20	3.64726f205275697a2c3535352d303130320a332c416e612054.sync.cdn-fotos.example
10.10.1.20	4.6f727265732c3535352d303130330a342c4d61727461204f6c.sync.cdn-fotos.example
10.10.1.20	5.766572612c3535352d303130340a.sync.cdn-fotos.example
10.10.1.148	www.ejemplo.org
10.10.1.148	www.ejemplo.org
```

`pc3` resuelve `www.ejemplo.org`, como cualquiera. Pero **`10.10.1.20` (`pc2`)** pregunta por nombres que nadie escribe: numerados, de 50 caracteres hexadecimales y todos bajo el mismo dominio. Así se ven, en general:

```console
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -Y 'dns.flags.response == 0 && len(dns.qry.name) > 40' -T fields -e dns.qry.name | awk -F. '{print $(NF-1) "." $NF}' | sort | uniq -c
     10 cdn-fotos.example
```

```anatomia
podman exec rl-router tshark -r /tmp/oficina.pcapng -Y 'dns.flags.response == 0 && len(dns.qry.name) > 40' -T fields -e dns.qry.name | awk -F. '{print $(NF-1) "." $NF}' | sort | uniq -c
tshark -r /tmp/oficina.pcapng → lee la captura guardada
-Y 'dns.flags.response == 0 → solo consultas DNS (no respuestas)
&& len(dns.qry.name) > 40' → cuyo nombre tiene más de 40 caracteres, típico de datos escondidos en el DNS
-T fields -e dns.qry.name → imprime solo el nombre consultado
| awk -F. '{print $(NF-1) "." $NF}' → separa por puntos (`-F.`) e imprime las dos últimas partes: el dominio base
| sort | uniq -c → agrupa y cuenta cuántas consultas hay por dominio
```

(10 y no 5, porque cada consulta pasa dos veces: de `pc2` al router por la `lan` y del router a internet por la `wan`.) Los trozos son bytes en hexadecimal. Juntándolos en orden y pasándolos por `xxd -r -p`, se ve qué salió:

```console
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -Y 'dns.flags.response == 0 && frame.interface_name == "lan" && dns.qry.name contains "cdn-fotos"' -T fields -e dns.qry.name | cut -d. -f2 | tr -d '\n' | podman exec -i rl-router xxd -r -p
folio,nombre,telefono
1,Laura Mendez,555-0101
2,Pedro Ruiz,555-0102
3,Ana Torres,555-0103
4,Marta Olvera,555-0104
```

Una lista de clientes, con nombres y teléfonos. No hizo falta ninguna respuesta: el DNS de internet contestó `REFUSED` a todo, pero el dato **ya había salido en la pregunta**. Un atacante real cifraría el contenido antes de trocearlo, y entonces solo quedaría la forma: nombres largos, aleatorios y muchos bajo un mismo dominio.

### Paso 6 — El equipo que llama a casa

Un programa malicioso suele «llamar a casa» cada cierto tiempo para pedir órdenes: es una **baliza** (*beacon*). Una persona navega a ratos; un programa, con reloj. Las peticiones HTTP del minuto, contadas:

```console
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -Y 'http.request' -T fields -e frame.interface_name -e ip.src -e http.request.method -e http.request.uri -e http.user_agent | sort | uniq -c
      6 lan	10.10.1.10	GET	http://www.ejemplo.org/	curl/8.14.1
     11 lan	10.10.1.20	GET	http://www.ejemplo.org/api/v2/ping?h=pc2	Mozilla/5.0
     11 wan	198.51.100.2	GET	/api/v2/ping?h=pc2	Mozilla/5.0
      6 wan	198.51.100.2	GET	/	curl/8.14.1
```

`pc2` otra vez: 11 veces la misma URL, con un `User-Agent` que dice ser un navegador (`Mozilla/5.0`) pero sin nada más, como no lo manda ningún navegador real. Lo que lo delata del todo es **el ritmo**. Para cada conexión nueva al proxy, el tiempo desde la anterior del mismo equipo:

```console
$ podman exec rl-router tshark -r /tmp/oficina.pcapng -Y 'frame.interface_name == "lan" && tcp.dstport == 3128 && tcp.flags.syn == 1 && tcp.flags.ack == 0' -T fields -e ip.src -e frame.time_relative | awk '{ if ($1 in t) printf "%s  +%.1f s\n", $1, $2 - t[$1]; t[$1] = $2 }'
10.10.1.20  +5.0 s
10.10.1.20  +5.0 s
10.10.1.10  +11.0 s
10.10.1.20  +5.0 s
10.10.1.10  +6.0 s
10.10.1.20  +5.0 s
10.10.1.20  +5.0 s
10.10.1.20  +5.0 s
10.10.1.10  +14.0 s
10.10.1.20  +5.0 s
10.10.1.10  +4.0 s
10.10.1.20  +5.0 s
10.10.1.10  +9.0 s
10.10.1.20  +5.0 s
10.10.1.20  +5.0 s
```

`pc1` navega a saltos (11, 6, 14, 4, 9 segundos): una persona. `pc2` abre una conexión **cada 5,0 segundos**, sin fallar una: una baliza. Las de verdad añaden algo de azar (*jitter*) para disimular, pero a lo largo de horas el patrón sigue saliendo.

`pc2` hace las dos cosas a la vez, la baliza y la fuga por DNS: es el equipo comprometido. `pc3` prueba contraseñas desde dentro, que también habría que investigar.

### Paso 7 — Lo que vio Suricata, y tus hallazgos

Suricata estuvo mirando todo el minuto, con más de 53 000 reglas:

```console
$ podman exec rl-router cat /var/log/suricata/fast.log
12/12/2026-21:15:52.465551  [**] [1:1000004:1] OFICINA posible escaneo de puertos [**] [Classification: Attempted Information Leak] [Priority: 2] {TCP} 198.51.100.66:34439 -> 198.51.100.2:22
```

Una alerta: la del escaneo, gracias a la regla 4 de la oficina. Ni la fuerza bruta (es de dentro a dentro, y las reglas ET de SSH miran lo que llega de fuera), ni la fuga por DNS, ni la baliza (no se parecen a ninguna firma). Un IDS y la búsqueda en capturas se complementan: las firmas encuentran lo conocido al momento; la búsqueda, lo que no tiene firma, mirando la forma del tráfico. Y lo encontrado se convierte en reglas nuevas (reto 2).

Apunta lo que encontraste:

```console
$ cp exercises/12-analisis-trafico/hallazgos.plantilla exercises/12-analisis-trafico/hallazgos.txt
$ nano exercises/12-analisis-trafico/hallazgos.txt
```

Ahora ya puedes leer [`trafico.sh`](trafico.sh) y comparar.

## Verifica

```console
$ bash exercises/12-analisis-trafico/check.sh
```

El check comprueba que la captura está en el router, con las dos interfaces y el incidente dentro, y revisa tus hallazgos.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ ¿Qué contestó `www.ejemplo.org` a la baliza? Saca la conversación HTTP completa de una de esas peticiones, tal como la vio la `wan`. ¿Qué cabecera añadió Squid?
2. ⭐⭐ Escribe una regla de Suricata que avise de consultas DNS con nombres muy largos y pruébala **sobre la captura**, sin tráfico nuevo. ¿Cuántas de las 5 consultas del túnel detecta? ¿Por qué no todas?
3. ⭐⭐ Repite la captura del paso 1 con un **filtro de captura** (`-f`, el de `tcpdump`) para guardar solo el DNS. ¿Cuánto ocupa comparada con la completa? ¿Qué pierdes?
4. ⭐⭐⭐ Escribe un pequeño detector de balizas: para cada origen y destino, la media y la desviación de los intervalos entre conexiones. Que marque a `pc2` y no a `pc1`.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `-q -z follow,http,ascii,N`, donde `N` es el `tcp.stream` de la petición (sácalo con `-T fields -e tcp.stream`).
- **2.** El *buffer* `dns.query` y la opción `bsize`. Suricata lee capturas con `-r`; con `-S` carga solo tu regla y con `-l` escribe los registros en otro directorio.
- **3.** `-f 'udp port 53'`. Compara con `ls -l` o `capinfos`. Piensa en lo que necesitarías si mañana resultara que el problema era otro.
- **4.** `tshark … -T fields -e ip.src -e ip.dst -e tcp.dstport -e frame.time_relative` para los SYN, y `awk` con sumas y sumas de cuadrados por clave.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

No hace falta: la captura queda en `/tmp/oficina.pcapng` del router, y `trafico.sh` termina solo al minuto.

## Resumen

| Pieza | Para qué |
|---|---|
| `tshark -i … -a duration:N -w` | Capturar en archivo y parar solo |
| pcapng | Formato de captura que recuerda la interfaz de cada paquete |
| `-r` | Leer una captura: el tráfico ya pasó, se mira las veces que haga falta |
| `-z io,phs` | Qué protocolos hay |
| `-z conv,ip`, `-z conv,tcp` | Quién habla con quién, cuánto y durante cuánto |
| `-Y` | Filtro de visualización (el de Wireshark), al leer |
| `-f` | Filtro de captura (el de `tcpdump`), al capturar: lo que no pasa, no se guarda |
| `-T fields -e` | Sacar campos sueltos para `sort`, `uniq`, `awk` |
| Escaneo | Muchos SYN a muchos puertos en muy poco tiempo |
| Fuerza bruta | Muchas conexiones cortas e iguales al mismo servicio |
| Túnel DNS | Nombres largos y raros, muchos bajo un mismo dominio |
| Baliza | Conexiones a intervalos casi fijos |
| *Threat hunting* | Buscar lo que no tiene firma, por la forma del tráfico |
