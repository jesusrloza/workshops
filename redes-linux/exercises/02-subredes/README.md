# 02 · Direcciones y subredes

> **Objetivo:** entender qué significa `10.10.1.77/26`: cómo el prefijo divide una dirección en red y equipo, calcular la dirección de red, el broadcast y cuántos equipos caben, reconocer los rangos especiales y dividir una red en subredes. Y ver que el kernel usa exactamente esa cuenta para decidir quién es "local".

## Antes de empezar

```console
$ bash exercises/02-subredes/check.sh --pre
```

Comprueba que existe la imagen de los equipos y que no quedan la red `rl-lan` ni el equipo `pc1` de antes. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Prepara un equipo

Vas a usar `pc1` como calculadora y como conejillo de indias:

```console
$ bash scripts/red.sh rl-lan
+ podman network create --internal --disable-dns --ipam-driver none --label lab.workshop=redes-linux rl-lan
✔ red rl-lan lista
$ bash scripts/equipo.sh pc1 rl-lan
+ podman run -d --name rl-pc1 --hostname pc1 --cap-add NET_ADMIN,NET_RAW --security-opt unmask=/proc/sys --label lab.workshop=redes-linux --dns none --network rl-lan:interface_name=eth0 localhost/rl-net:1
✔ equipo pc1 listo. Entra con:  podman exec -it rl-pc1 sh
```

### Paso 2 — Una IPv4 son 32 bits

Una dirección IPv4 son 4 bytes (**octetos**) de 8 bits; cada octeto se escribe en decimal, de 0 a 255:

| | Octeto 1 | Octeto 2 | Octeto 3 | Octeto 4 |
|---|---|---|---|---|
| Decimal | `192` | `168` | `10` | `77` |
| Binario | `11000000` | `10101000` | `00001010` | `01001101` |

Para pasar un octeto a binario, réstale los valores de cada bit de mayor a menor: `128 64 32 16 8 4 2 1`. Por ejemplo, 77 = 64 + 8 + 4 + 1 → `01001101`.

### Paso 3 — El prefijo parte la dirección en dos

El **prefijo** (`/26`) dice cuántos bits, empezando por la izquierda, son **la red**. El resto identifican **al equipo** dentro de esa red:

```text
192.168.10.77/26
11000000.10101000.00001010.01 | 001101
└──────── 26 bits: RED ──────┘ └ 6 bits: EQUIPO
```

La **máscara** es lo mismo escrito como dirección: 26 unos y 6 ceros → `11111111.11111111.11111111.11000000` → `255.255.255.192`.

Con esos bits salen tres datos:

- **Dirección de red:** los bits de equipo a **0** → `192.168.10.64`. Es el nombre de la red; no se asigna a ningún equipo.
- **Broadcast:** los bits de equipo a **1** → `192.168.10.127`. Un paquete a esa dirección le llega a todos los de la red.
- **Equipos útiles:** todo lo que hay en medio, de `.65` a `.126`: 2⁶ − 2 = **62**.

Compruébalo con `ipcalc` (dentro del equipo):

```console
$ podman exec rl-pc1 ipcalc -nbm 192.168.10.77/26
NETMASK=255.255.255.192
BROADCAST=192.168.10.127
NETWORK=192.168.10.64
```

Los prefijos que más vas a ver:

| Prefijo | Máscara | Direcciones | Equipos útiles | Uso típico |
|---|---|---|---|---|
| `/8` | `255.0.0.0` | 16 777 216 | 16 777 214 | `10.0.0.0/8` entero |
| `/16` | `255.255.0.0` | 65 536 | 65 534 | una red grande de empresa |
| `/24` | `255.255.255.0` | 256 | 254 | la red de casa o de una oficina |
| `/26` | `255.255.255.192` | 64 | 62 | una planta, un departamento |
| `/30` | `255.255.255.252` | 4 | 2 | un enlace entre dos routers |
| `/32` | `255.255.255.255` | 1 | — | una sola dirección (en rutas y firewalls) |

> 💡 **Tip:** cada bit menos de prefijo **duplica** el tamaño: `/25` = 128 direcciones, `/24` = 256, `/23` = 512. Y la cuenta "rápida" de un `/26` en el último octeto: los bloques van de 64 en 64 (0, 64, 128, 192); `.77` cae en el que empieza en 64.

### Paso 4 — El kernel hace la misma cuenta

Dale a `pc1` la dirección `10.10.1.77/26` y mira qué ruta crea solo:

```console
$ podman exec -it rl-pc1 sh
pc1:/# ip addr add 10.10.1.77/26 dev eth0
pc1:/# ip route
10.10.1.64/26 dev eth0 proto kernel scope link src 10.10.1.77
pc1:/# ip route get 10.10.1.100
10.10.1.100 dev eth0 src 10.10.1.77 uid 0
    cache
pc1:/# ip route get 10.10.1.130
RTNETLINK answers: Network unreachable
```

Al poner la dirección, el kernel calcula la red (`10.10.1.64/26`) y crea una ruta "directamente conectada". `.100` está dentro (`.64`–`.127`): se le hablaría directamente por `eth0`. `.130` está fuera, y como `pc1` no tiene ruta por defecto, no hay forma de llegar.

Cambia el prefijo a `/24` y repite la pregunta:

```console
pc1:/# ip addr del 10.10.1.77/26 dev eth0
pc1:/# ip addr add 10.10.1.77/24 dev eth0
pc1:/# ip route get 10.10.1.130
10.10.1.130 dev eth0 src 10.10.1.77 uid 0
    cache
pc1:/# ip addr del 10.10.1.77/24 dev eth0
pc1:/# ip addr add 10.10.1.77/26 dev eth0
pc1:/# exit
```

Con `/24`, `.130` es "local". **El prefijo decide con quién hablas directamente**: si dos equipos del mismo switch tienen prefijos que no encajan, uno creerá que el otro está fuera y no se hablarán (lo provocarás en el ejercicio 03). Al final, `pc1` vuelve a `/26`.

> ⚠️ **Cuidado:** `ip addr replace 10.10.1.77/24` **no** cambia el prefijo: añade una segunda dirección. Para cambiarlo, `del` y `add`.

### Paso 5 — Los rangos especiales

No todas las direcciones son iguales. Estas tienes que reconocerlas de un vistazo:

| Rango | Qué es |
|---|---|
| `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16` | **Privadas** (RFC 1918): redes internas; no existen en internet. Ojo: `172.16.0.0/12` va de `172.16.0.0` a `172.31.255.255` |
| `127.0.0.0/8` | **Loopback**: el propio equipo |
| `169.254.0.0/16` | **Link-local**: la dirección que se pone un equipo cuando pide IP por DHCP y nadie le contesta. Si la ves, **hay un problema de DHCP** |
| `100.64.0.0/10` | **CGNAT**: la red entre tu router y tu operador, cuando el operador también hace NAT |
| `192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24` | **Documentación**: para ejemplos y manuales. En este taller hacen de "internet" |
| `224.0.0.0/4` | **Multicast**: un paquete para un grupo de equipos (OSPF lo usa, ejercicio 13) |
| `0.0.0.0` | "Cualquier dirección" (en `ss`, paso 6 del 01) o "ninguna todavía" (al pedir DHCP) |

### Paso 6 — Divide una red en subredes

Te dan `10.20.0.0/24` y necesitas **4 redes iguales** (una por departamento). Para 4 hacen falta 2 bits más de red (2² = 4): `/24` + 2 = `/26`, de 64 direcciones cada una.

```console
$ python3 -c 'import ipaddress as i; print(*i.ip_network("10.20.0.0/24").subnets(new_prefix=26), sep="\n")'
10.20.0.0/26
10.20.0.64/26
10.20.0.128/26
10.20.0.192/26
$ podman exec rl-pc1 ipcalc -nbm 10.20.0.128/26
NETMASK=255.255.255.192
BROADCAST=10.20.0.191
NETWORK=10.20.0.128
```

El módulo `ipaddress` de Python es una calculadora de redes excelente para scripts. Pero haz la cuenta primero de cabeza: en un examen o en una incidencia no siempre tienes Python a mano.

### Paso 7 — Contesta las preguntas

```console
$ cp exercises/02-subredes/respuestas.plantilla exercises/02-subredes/respuestas.txt
$ nano exercises/02-subredes/respuestas.txt
```

Hazlas **a mano** (papel y la tabla del paso 3). Usa `ipcalc` solo para comprobar.

## Verifica

```console
$ bash exercises/02-subredes/check.sh
```

Corrige las respuestas y comprueba que `pc1` quedó con `10.10.1.77/26`.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ ¿Cuántos equipos caben en un `/28`? ¿Y cuál es su máscara?
2. ⭐⭐ Una red `/31` tiene 2 direcciones y, según la fórmula, 0 equipos útiles. Sin embargo, se usa en enlaces entre routers. ¿Por qué? Prueba a ponerle `10.0.0.0/31` a `pc1`.
3. ⭐⭐ Necesitas redes para tres departamentos de 100, 50 y 20 equipos dentro de `10.30.0.0/24`, sin solaparse. Propón un reparto (prefijo de cada una).
4. ⭐⭐⭐ Escribe una función de bash `misma_red IP1 IP2 PREFIJO` que diga si dos IPs están en la misma red, **sin** Python ni `ipcalc`.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** 32 − 28 = 4 bits de equipo.
- **2.** Busca "RFC 3021". En un enlace punto a punto, ¿hace falta broadcast?
- **3.** Empieza por la más grande: ¿qué prefijo da al menos 100 equipos?
- **4.** Pasa cada IP a un número de 32 bits con `IFS=. read -r a b c d` y aritmética de bash; la máscara es `(0xFFFFFFFF << (32 - P)) & 0xFFFFFFFF`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** 2⁴ − 2 = 14 equipos; máscara `255.255.255.240`.
- **2.** En un `/31` no hay red ni broadcast: las dos direcciones son de los dos extremos del enlace. Ahorra direcciones (un `/30` gasta 4 para 2 equipos).
- **3.** 100 → `/25` (126); 50 → `/26` (62); 20 → `/27` (30). Colócalas en orden: `.0/25`, `.128/26`, `.192/27`.
- **4.** Compara `(ip1 & mascara) == (ip2 & mascara)`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ bash scripts/cleanup.sh -y
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `ipcalc -nbm IP/PREFIJO` | Red, broadcast y máscara (busybox, dentro de los equipos) |
| `ip addr add IP/PREFIJO dev IFAZ` / `ip addr del …` | Poner / quitar una dirección |
| `ip route get IP` | ¿Es local o hace falta un router? |
| `python3 -c 'import ipaddress …'` | Calculadora de redes para scripts |
