# 15 · Reto: monta la sede 2

> **Objetivo:** montar sin guía una sede nueva completa a partir de una especificación, como harías en un trabajo real: cables, direcciones, OSPF hacia la oficina, DHCP, DNS y su propia salida a internet con NAT. Lo has hecho todo antes, pieza a pieza. Ahora toca juntarlo.

![La sede 2: router2 une la red 10.20.1.0/24 con la oficina por dos enlaces OSPF y sale a internet por su propia línea con NAT](../../docs/assets/diagrams/sede2.svg)

La empresa abre una segunda sede. La oficina central ya funciona: LAN, DMZ con `srv`, DHCP, DNS, NAT hacia internet y OSPF con dos enlaces preparados hacia la sede nueva. Al otro lado de los enlaces no hay nada. Tu trabajo es montar la sede 2 para que cumpla la especificación de abajo. No hay pasos: hay una lista de requisitos y un `check.sh` que comprueba la **matriz de conectividad**, es decir, quién tiene que llegar a quién y con qué nombre.

## Antes de empezar

Partes de la oficina central completa, con OSPF esperando en los enlaces. Constrúyela así (borra lo que haya del taller):

```console
$ bash scripts/escenario.sh sede1
$ bash exercises/15-reto-sede2/check.sh --pre
```

## Pasos

### Paso 1 — Mira lo que hay

```console
$ bash scripts/topologia.sh
EQUIPO     INTERFAZ   ESTADO IPv4
pc1        eth0       UP     10.10.1.10/24
           ↳ ruta por defecto → 10.10.1.254
pc2        eth0       UP     10.10.1.20/24
pc3        eth0       UP     10.10.1.136/24
           ↳ ruta por defecto → 10.10.1.254
router     dmz        UP     10.10.2.254/24
           enlace2    UP     10.99.2.1/30
           enlace1    UP     10.99.1.1/30
           wan        UP     198.51.100.2/24
           lan        UP     10.10.1.254/24
           ↳ reenvía (ip_forward=1)
srv        eth0       UP     10.10.2.10/24
           ↳ ruta por defecto → 10.10.2.254
web        eth0       UP     198.51.100.80/24

RED        EQUIPOS
rl-dmz     router srv
rl-enlace1 router
rl-enlace2 router
rl-isp     router web
rl-lan     pc1 pc2 pc3 router
```

`rl-enlace1` y `rl-enlace2` solo tienen un equipo enchufado: el otro extremo es tuyo. `router` ya corre OSPF con la configuración del ejercicio 13 (`podman exec rl-router vtysh -c 'show running-config'`).

### Paso 2 — La especificación

**Equipos y direcciones**

| Equipo | Interfaz | Red | Dirección | Notas |
|---|---|---|---|---|
| `router2` | `sede2` | `rl-sede2` (nueva) | 10.20.1.254/24 | Puerta de enlace, DHCP y DNS de la sede. Corre FRR |
| | `enlace1` | `rl-enlace1` | 10.99.1.2/30 | Enlace principal con la oficina |
| | `enlace2` | `rl-enlace2` | 10.99.2.2/30 | Enlace de respaldo |
| | `wan` | `rl-isp` | 198.51.100.3/24 | Su propia línea a internet |
| `pc4` | `eth0` | `rl-sede2` | 10.20.1.10/24, fija | Ruta y DNS escritos a mano |
| `pc5` | `eth0` | `rl-sede2` | Por DHCP | No configures nada a mano |

**Servicios de `router2`**

| Pieza | Requisito |
|---|---|
| OSPF | Área 0, vecino de `router` por los dos enlaces. `enlace1` coste 10, `enlace2` coste 100. Anuncia la 10.20.0.0/16 |
| DHCP | Pool 10.20.1.100–10.20.1.150, préstamos de 1 hora. Da la ruta por defecto y el DNS (los dos, 10.20.1.254) |
| DNS | Resuelve él mismo la zona `sede2.oficina.lab` (`router2` y `pc4`). Pregunta a `srv` (10.10.2.10) por el resto de `oficina.lab`, y al DNS de internet (198.51.100.80) por todo lo demás |
| NAT | *Masquerade* solo hacia `wan`. Entre sedes, las direcciones viajan sin traducir |

**Reglas**

- No toques `router`, `srv` ni `web`: la oficina central y la internet ya funcionan.
- Todo lo de la sede 2 empieza por `rl-` (así `cleanup.sh` lo encuentra).

### Paso 3 — Un orden que funciona

De abajo arriba, como en el ejercicio 14: no pases a la siguiente fila sin comprobar la anterior.

| # | Capa | Cómo compruebas que está bien | Si te atascas |
|---|---|---|---|
| 1 | Cables | `bash scripts/topologia.sh`: `router2` aparece en las cuatro redes | 00b y 13 (`equipo.sh --frr`) |
| 2 | Direcciones | `router2` hace `ping` a 10.99.1.1, 10.99.2.1 y 198.51.100.80 | 04 |
| 3 | OSPF | `show ip ospf neighbor` en `router2`: dos vecinos en `Full` | 13 (la configuración de `router2` sirve) |
| 4 | Equipos | `pc4` llega a `srv`; `pc5` recibe IP, ruta y DNS | 04 y 08 |
| 5 | DNS | `pc5` resuelve `pc4.sede2.oficina.lab`, `www.oficina.lab` y `ejemplo.org` | 09 |
| 6 | NAT | `pc5` abre `http://ejemplo.org/` | 07 |

Una pista para el DNS y el DHCP: un solo `dnsmasq` puede hacer las dos cosas, con un archivo de configuración que junte lo del 08 y lo del 09. Cuando dos reglas `server=` o `local=` encajan con un nombre, gana el dominio más largo.

> 🛡️ **En seguridad:** una sede con salida propia a internet es más rápida y no depende del enlace, pero es un segundo punto de entrada que hay que vigilar igual que el primero. Por eso muchas empresas obligan a que todo el tráfico de las sedes salga por la central, donde está el firewall. Fíjate también en que `router2` responde al DNS de cualquiera que le pregunte en `rl-sede2` y resuelve nombres internos de la oficina: eso es justo lo que se quiere dentro y lo que nunca debe verse desde `wan`. En *Seguridad de redes* pondrás un firewall en cada sede.

## Verifica

```console
$ bash exercises/15-reto-sede2/check.sh
== 15 · Reto: la sede 2 ==
Cables y direcciones
  ✔ router2 en rl-sede2, rl-enlace1, rl-enlace2 y rl-isp
  ✔ router2: sede2 10.20.1.254/24
  ✔ router2: enlace1 10.99.1.2/30 y enlace2 10.99.2.2/30
  ✔ router2: wan 198.51.100.3/24
  ✔ router2 reenvía (ip_forward=1)
OSPF
  ✔ vecinos en Full por enlace1 y enlace2
  ✔ enlace2 es de respaldo también desde router2 (coste 100)
  ✔ router aprende la sede 2 por OSPF, por enlace1
  ✔ router2 aprende la DMZ por OSPF, por enlace1
DHCP
  ✔ pc5 tiene una IP del pool prestada por router2 (10.20.1.122)
  ✔ pc5 recibió la ruta por defecto (10.20.1.254)
  ✔ pc5 recibió el DNS (10.20.1.254)
DNS (desde pc5, con su resolvedor)
  ✔ pc4.sede2.oficina.lab → 10.20.1.10 (lo responde router2)
  ✔ www.oficina.lab → 10.10.2.10 (lo pregunta a srv)
  ✔ ejemplo.org → 198.51.100.80 (lo pregunta a internet)
NAT
  ✔ router2 hace masquerade solo por wan
  ✔ web no tiene ruta hacia la sede 2 (como en internet)
Matriz de conectividad
  ✔ pc5 → pc4 (misma sede)
  ✔ pc1 → pc5 (sede 1 → sede 2)
  ✔ pc4 → srv (sede 2 → DMZ)
  ✔ pc4 abre http://www.oficina.lab/ (DNS y enlace)
  ✔ pc5 abre http://ejemplo.org/ (DNS y NAT por la línea propia)

Resultado: 22 correctas, 0 pendientes
🎉 ¡Sede 2 en marcha! Has terminado Redes Linux.
```

Si algo sale en rojo, la pista dice qué pieza falla. Si son varias, arregla primero la de más abajo: un vecino OSPF caído rompe también el DNS y la matriz.

La solución completa, comentada y en el mismo orden, está en [`solution/`](solution/README.md). Mírala cuando el check esté en verde, para comparar, o si llevas un buen rato atascado en una capa.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Haz que la **sede 1** también resuelva los nombres de la sede 2: que `pc1` encuentre `pc4.sede2.oficina.lab`. Ahora sí puedes tocar el resolvedor de `router`.
2. ⭐⭐ Cambia `pc4` a DHCP sin que pierda su 10.20.1.10: una **reserva** en `router2` por su MAC.
3. ⭐⭐⭐ Corta `enlace1` por el lado de `router2` y pasa otra vez el `check.sh`. ¿Qué líneas se ponen en rojo y cuáles de la matriz siguen en verde? ¿Por qué? Después, vuelve a levantarlo.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** ¿A quién pregunta hoy el resolvedor de `router` por los nombres de `oficina.lab`? ¿Sabe ese servidor algo de la sede 2?
- **2.** `dnsmasq --help | grep dhcp-host`. Necesitas la MAC de `pc4`: `/sys/class/net/eth0/address`.
- **3.** Repasa el paso 6 del ejercicio 13. ¿Qué comprueba cada grupo del `check.sh`: el camino o que el tráfico llegue?

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** Una línea `server=/sede2.oficina.lab/10.20.1.254` en `/etc/resolvedor.conf` de `router` (gana a la de `oficina.lab` por ser más larga), y reinicia ese `dnsmasq`: `kill $(cat /run/dnsmasq-dns.pid)` y arráncalo otra vez.
- **2.** `dhcp-host=MAC,pc4,10.20.1.10` en `/etc/sede2.conf` de `router2`, reinicia su `dnsmasq`, y en `pc4` quita la dirección (`ip addr flush dev eth0`) y pide una con `udhcpc`.
- **3.** `ip link set enlace1 down` en `router2`, espera unos 8 segundos y pasa el `check.sh`. Se ponen en rojo las comprobaciones de OSPF que nombran `enlace1`. La matriz sigue en verde porque el tráfico pasa por `enlace2`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Es el último ejercicio, así que puedes borrarlo todo (con `--images` se borra también la imagen de los equipos):

```console
$ bash scripts/cleanup.sh -y
```

`bash scripts/escenario.sh sede1` reconstruye la oficina central para repetir el reto, y `bash exercises/15-reto-sede2/solution/sede2.sh` monta encima la sede 2.

## Resumen de comandos

Nada nuevo: es todo lo del taller junto. Las piezas, por ejercicio:

| Pieza | Comandos | Ejercicio |
|---|---|---|
| Cables | `bash scripts/red.sh` · `bash scripts/equipo.sh [--frr]` | 00b, 13 |
| Direcciones y rutas | `ip addr add` · `ip route add` · `sysctl -w net.ipv4.ip_forward=1` | 03, 04 |
| NAT | `nft add table/chain/rule … masquerade` | 07 |
| DHCP | `dnsmasq` con `dhcp-range` y `dhcp-option` · `udhcpc -i eth0 -f -q -n` | 08 |
| DNS | `dnsmasq` con `local=`, `host-record=` y `server=` · `dig` · `getent hosts` | 09 |
| OSPF | `/etc/frr/frr.conf` · `vtysh -c 'show ip ospf neighbor'` | 13 |
| Diagnóstico | De abajo arriba: `ip -br link` → `ip -br addr` → `ip route` → servicio | 14 |
