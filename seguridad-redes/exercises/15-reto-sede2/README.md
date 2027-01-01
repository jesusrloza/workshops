# 15 · Reto: un administrador en la sede 2

> **Objetivo:** dar de alta, sin guía, a un administrador nuevo que trabaja en la sede 2, y dejar esa sede tan protegida como la central. Es todo lo del taller junto: firewall por zonas, el túnel entre sedes, el proxy, SSH con claves, la CA, el acceso por identidad del 14, una regla del IDS y una captura que demuestre que el tráfico va cifrado.

Sigues con la red del 14. La sede 2 (`router2` y `pc4`, del 08 y el 09) está unida a la oficina por IPsec, pero se quedó a medias: `router2` no tiene firewall, y `pc4` no navega ni resuelve nombres. Ahora la empresa contrata a **luis**, que administrará `srv` desde `pc4`. Tu trabajo es que pueda hacerlo **sin abrir nada más de lo necesario**. No hay pasos: hay una especificación y un `check.sh` que comprueba cada requisito, y también que no hayas roto nada de lo que ya funcionaba.

## Antes de empezar

```console
$ bash exercises/15-reto-sede2/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 14` reconstruye la red (tarda un par de minutos: repite la captura del 12).

## Pasos

### Paso 1 — Mira lo que hay

`router2` no tiene ninguna regla, y su IKE le contesta a cualquiera desde internet (lo viste en el 09):

```console
$ podman exec rl-router2 nft list ruleset
$ podman exec rl-atacante nmap -n -sU -p 500 198.51.100.3
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-15 23:57 +0000
Nmap scan report for 198.51.100.3
Host is up (0.00013s latency).

PORT    STATE SERVICE
500/udp open  isakmp
MAC Address: D2:B3:3E:03:57:78 (Unknown)

Nmap done: 1 IP address (1 host up) scanned in 0.23 seconds
```

Desde `pc4`, el túnel funciona, pero nada más:

```console
$ podman exec rl-pc4 ping -c 2 10.10.2.10
PING 10.10.2.10 (10.10.2.10) 56(84) bytes of data.
64 bytes from 10.10.2.10: icmp_seq=1 ttl=62 time=0.153 ms
64 bytes from 10.10.2.10: icmp_seq=2 ttl=62 time=0.255 ms

--- 10.10.2.10 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1064ms
rtt min/avg/max/mdev = 0.153/0.204/0.255/0.051 ms
$ podman exec rl-pc4 ssh -o BatchMode=yes -o ConnectTimeout=5 10.10.2.10 true
ssh: connect to host 10.10.2.10 port 22: Operation timed out
$ podman exec rl-pc4 curl -s --max-time 5 -o /dev/null -w '%{http_code}\n' -x http://10.10.1.254:3128 http://ejemplo.org/
403
$ podman exec rl-router tail -n 1 /var/log/squid/access.log
1797379057.429      0 10.20.1.10 TCP_DENIED/403 3839 GET http://ejemplo.org/ - HIER_NONE/- text/html
$ podman exec rl-router nft list set inet filtro admins
table inet filtro {
	set admins {
		type ipv4_addr
		flags interval
		elements = { 10.10.1.10, 10.10.9.0/24 }
	}
}
```

El SSH se pierde en el router (`pc4` no está en `@admins`, del 14), y Squid no conoce a la sede 2 (solo deja navegar a `10.10.0.0/16`, del 10). Las dos cosas están bien: **nadie** tiene acceso hasta que se le da.

### Paso 2 — La especificación

**Quién es quién**

| Equipo | Dirección | Papel |
|---|---|---|
| `pc4` | 10.20.1.10 (sede 2) | El equipo de luis |
| `router2` | 10.20.1.254 (`lan`), 198.51.100.3 (`wan`), `oficina` (el túnel) | El router de la sede 2 |
| `pc2` | 10.10.1.20 | La CA de la oficina (07) |
| `srv` | 10.10.2.10 | Lo que luis administra: SSH y el panel `/admin/` |

**Requisitos**

| Pieza | Requisito |
|---|---|
| Firewall de `router2` | Tabla `inet` con `entrada` y `reenvío` en política *drop*. Desde `wan`, solo IKE (UDP 500 y 4500) y ESP, y **solo** desde `router` (198.51.100.2). De la sede 2 a la oficina, todo por el túnel; de la oficina a la sede 2, solo ping (la sede 2 no ofrece servicios). Nada de la sede 2 sale directo a internet |
| Navegación | `pc4` usa el DNS del router (10.10.1.254) y navega por su Squid (`http://10.10.1.254:3128`), con las mismas prohibiciones que la LAN |
| SSH de luis | Usuario `luis` en `srv`, sin contraseña, solo con clave. La clave se genera en `pc4` y la privada no sale de ahí. `pc4` (solo `pc4`, no toda la sede 2) entra en `@admins`. La huella de `srv` en `known_hosts` de `pc4`, comprobada |
| Panel de luis | Certificado de cliente `CN=luis` firmado por la CA de `pc2`, con la clave generada en `pc4` (`/root/luis.key` y `/root/luis.crt`). `pc4` se fía de la CA. `/admin/` deja entrar a luis por su certificado |
| Detección | Una regla de Suricata (sid 1000010) que avise cuando un equipo de la LAN que **no** administra intenta el SSH de `srv`. El firewall ya lo corta: la regla es para enterarte de que alguien lo intentó |
| Evidencia | Una captura en la `wan` de `router2` mientras luis entra en `srv`: solo tiene que verse ESP, nunca SSH |

**Reglas**

- No toques `web`, `atacante` ni el DNAT: desde internet, la oficina sigue enseñando solo el 80 y el 443.
- Lo que ya funcionaba tiene que seguir funcionando: `ana` entra en el panel y en `pc1` por el bastión, y `pc3` sigue sin SSH a `srv`.

### Paso 3 — Un orden que funciona

No pases a la siguiente fila sin comprobar la anterior. Cuidado con la primera: si el firewall de `router2` corta el túnel, todo lo demás falla.

| # | Pieza | Cómo compruebas que está bien | Si te atascas |
|---|---|---|---|
| 1 | Firewall de `router2` | `pc4` sigue llegando a `srv`; el `nmap -sU` del paso 1 ya no dice `open`; `swanctl --list-sas` en `router2` sigue en `ESTABLISHED` | 03 y reto 2 del 09 |
| 2 | Navegación | `pc4` resuelve `www.oficina.lab` y abre `http://ejemplo.org/` con `curl -x` | 10 (paso 2) |
| 3 | SSH de luis | `ssh -o BatchMode=yes luis@srv.oficina.lab hostname` desde `pc4` | 06 (pasos 3 y 4) y 14 (paso 3) |
| 4 | Panel de luis | `curl --cert … https://www.oficina.lab/admin/` desde `pc4`, sin `-k` | 07 (paso 5) y reto 2 del 14 |
| 5 | Detección | `nc -w 1 10.10.2.10 22` desde `pc3` y la alerta en `fast.log` del router; desde `pc1`, ninguna | 11 (paso 4) |
| 6 | Evidencia | `tshark` en la `wan` de `router2` mientras luis entra, y `-z io,phs` sobre la captura | 12 (pasos 1 y 2) |

Algunas pistas que te ahorran tiempo:

- En `router2`, las interfaces se llaman `lan`, `wan` y `oficina` (la `xfrm` del 09). El tráfico del túnel entra cifrado por `wan` hacia el propio `router2` (cadena `entrada`) y sale ya descifrado por `oficina` (cadena `reenvío`).
- `sede2 . dmz` salta a `lan_dmz` en el router de la oficina (08): el `@admins` del 14 ya vale para la sede 2.
- En Suricata, una dirección con excepciones se escribe `[red,!ip]`. `suricatasc -c reload-rules` tarda unos 20 segundos.
- `tshark` y AppArmor: la captura, en `/tmp` (12).

> 🛡️ **En seguridad:** dar de alta a alguien es tocar cinco sitios (`sshd`, `authorized_keys`, `@admins`, el `map` de nginx y la CA), y darle de baja, los mismos cinco. Un olvido en la baja es un acceso que nadie vigila. Por eso las empresas centralizan la identidad (un directorio, un proveedor de identidad, certificados de vida corta) y los firewalls como FortiGate permiten políticas por **usuario o grupo** en lugar de por IP: se quita a luis del grupo y desaparece de todas las reglas a la vez. Lo verás en el reto 3.

## Verifica

```console
$ bash exercises/15-reto-sede2/check.sh
== 15 · Reto: un administrador en la sede 2 ==
Firewall de router2
  ✔ router2: entrada y reenvío con política drop
  ✔ desde internet, el IKE de router2 ya no contesta a cualquiera
  ✔ el túnel sigue en pie: pc4 llega a srv
  ✔ de la oficina a la sede 2, solo ping (pc3 no llega al 22 de pc4)
  ✔ pc4 no sale directo a internet
La sede 2 navega por la central
  ✔ pc4 usa el DNS de la oficina
  ✔ pc4 navega por el proxy del router
  ✔ el proxy bloquea a la sede 2 lo mismo que a la LAN
luis: SSH
  ✔ luis existe en srv y no tiene contraseña
  ✔ luis entra en srv desde pc4 con su clave
  ✔ @admins tiene a pc4, pero no a toda la sede 2
luis: el panel
  ✔ el certificado de luis (CN=luis) lo firma la CA de la oficina
  ✔ pc4 se fía de la CA: abre https://www.oficina.lab/ sin -k
  ✔ /admin/ con el certificado de luis: el panel
  ✔ /admin/ desde pc4 sin certificado: 403
Detección
  ✔ Suricata avisa cuando pc3 intenta el SSH de srv (sid 1000010)
  ✔ … y no cuando entra pc1, que administra
Evidencia: el túnel cifra
  ✔ en la wan de router2, el SSH de luis solo se ve como ESP
Nada roto
  ✔ desde internet, la oficina solo enseña 80 y 443
  ✔ ana sigue entrando en pc1 por el bastión desde casa
  ✔ ana sigue en el panel; pc3 sigue sin SSH a srv

Resultado: 21 correctas, 0 pendientes
🎉 ¡La oficina, de punta a punta! Has terminado Seguridad de redes.
```

Algunas líneas salen en verde desde el principio (las de «Nada roto» y un par más): vigilan que no rompas nada por el camino. El check tarda unos 20 segundos, porque hace sus propias pruebas: un intento de SSH desde `pc3`, otro desde `pc1` y una captura de 4 segundos en `router2`.

La solución completa, comentada y en el mismo orden, está en [`solution/`](solution/README.md). Mírala cuando el check esté en verde, para comparar, o si llevas un buen rato atascado en una pieza.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ **Zero trust también entre sedes.** El router de la oficina sigue dejando pasar todo entre la LAN y la sede 2 (`"lan" . "sede2" : accept` y al revés, del 08). Haz que la LAN solo pueda hacer ping a la sede 2, y que la sede 2 no pueda abrir nada en la LAN. ¿Sigue en verde el `check.sh`?
2. ⭐⭐ **La clave, solo desde su equipo.** Que `sshd` acepte a luis solo si viene de `pc4`. Después, simula que le roban la clave: cópiala a `pc1` y prueba a entrar con ella.
3. ⭐⭐⭐ **Luis se va de la empresa.** Dale de baja en todo. Empieza por el certificado: aunque borres su línea del `map`, sigue siendo un certificado válido de la CA durante 30 días. Revócalo con una **CRL** y haz que nginx la use. Después, el resto. ¿Cuántos sitios tocaste?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Como en el 03: una cadena nueva y `delete element` / `add element` en el mapa `zonas`. ¿Necesita `pc4` alguna casilla `sede2 . lan` para el DNS y el proxy? Piensa en qué cadena ve el tráfico que va **al** router.
- **2.** `man sshd_config`, en `AllowUsers`: además del usuario, admite un patrón de origen.
- **3.** `openssl ca` sabe revocar y generar la CRL, pero necesita un archivo de configuración mínimo y una base de datos (`index.txt`). En nginx, `ssl_crl`. Para el resto, repasa la nota 🛡️ del paso 3.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `nft add chain inet filtro lan_sede2`, una regla `icmp type echo-request accept` en ella, y en `zonas` borra las dos casillas y añade solo `"lan" . "sede2" : jump lan_sede2`. El DNS y el proxy van **al** router (cadena `input`, que no filtra), así que no hace falta casilla `sede2 . lan`. El check sigue en verde.
- **2.** `AllowUsers ana luis@10.20.1.10` en `10-oficina.conf`, y `kill -HUP` a `sshd`. Desde `pc1`, con la clave robada: `Permission denied (publickey)`.
- **3.** En `pc2`: un `crl.cnf` con `database = /root/ca/index.txt`, `default_md = sha256` y `default_crl_days`; después `openssl ca -config crl.cnf -cert ca.crt -keyfile ca.key -revoke luis.crt` y `-gencrl -out ca.crl`. La CRL va a `srv` y `ssl_crl /etc/tls/ca.crl;` junto a `ssl_client_certificate`. Luis recibe un 400. Luego: fuera de `@admins`, de `AllowUsers` y del `map`, y `deluser --remove-home luis`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Es el último ejercicio, así que puedes borrarlo todo (con `--images` se borra también la imagen de los equipos):

```console
$ bash scripts/cleanup.sh -y
```

`bash scripts/escenario.sh 14` reconstruye la red para repetir el reto, y `bash exercises/15-reto-sede2/solution/reto.sh` monta encima la solución.

## Resumen de comandos

Nada nuevo: es todo lo del taller junto. Las piezas, por ejercicio:

| Pieza | Comandos | Ejercicio |
|---|---|---|
| Firewall de host y por zonas | `nft -f` · `policy drop` · `ct state established,related` · `iifname … oifname …` | 02, 03 |
| Túnel entre sedes | `swanctl --list-sas` | 09 |
| Proxy | `acl … src` · `squid -k parse` · `squid -k reconfigure` · `curl -x` | 10 |
| SSH | `ssh-keygen -N ''` · `authorized_keys` · `AllowUsers` · `ssh-keyscan` + `ssh-keygen -lF` | 06 |
| CA y certificados | `openssl req -new` · `openssl x509 -req -CA … -extfile cliente.ext` · `openssl verify` | 07 |
| Zero trust | `nft add element inet filtro admins` · el `map` de nginx con `$ssl_client_s_dn` | 14 |
| IDS | Una regla en `oficina.rules` · `suricatasc -c reload-rules` · `fast.log` | 11 |
| Análisis | `tshark -i … -a duration:N -w /tmp/…` · `tshark -r … -q -z io,phs` | 12 |
