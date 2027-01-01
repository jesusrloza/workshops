# Soluciones · 02

## Las preguntas

Las respuestas están en [`respuestas.txt`](respuestas.txt). El razonamiento:

1. **`192.168.10.64`.** /26 → bloques de 64 en el último octeto (0, 64, 128, 192); 77 cae en el de 64.
2. **`192.168.10.127`.** La última del bloque: 64 + 64 − 1.
3. **62.** 2⁶ = 64 direcciones, menos red y broadcast.
4. **`255.255.240.0`.** 20 unos: 8 + 8 + 4 → el tercer octeto es `11110000` = 240.
5. **29.** 248 = `11111000`: 5 unos, más los 24 de los tres `255` = 29.
6. **No.** Con /25, el último octeto se parte en dos bloques de 128: .20 está en 0–127 y .200 en 128–255.
7. **`172.20.5.1`.** El rango privado es `172.16.0.0/12`, de 172.**16** a 172.**31**. `172.15` y `192.169` son públicas: son trampas clásicas.
8. **`10.20.0.128/26`.** Las cuatro son .0, .64, .128 y .192.
9. **23.** /24 = 254 equipos (no llega); /23 = 2⁹ − 2 = 510.
10. **link-local.** `169.254.0.0/16`: un equipo sin respuesta de DHCP.

## Retos

**1.** 14 equipos (2⁴ − 2); máscara `255.255.255.240`.

**2.**
```console
$ podman exec rl-pc1 ip addr add 10.0.0.0/31 dev eth0
$ podman exec rl-pc1 ip route
10.0.0.0/31 dev eth0 proto kernel scope link src 10.0.0.0
10.10.1.64/26 dev eth0 proto kernel scope link src 10.10.1.77
$ podman exec rl-pc1 ip addr del 10.0.0.0/31 dev eth0
```
Linux lo acepta: en un `/31` (RFC 3021) no hay dirección de red ni broadcast, las dos son de los extremos del enlace. En un enlace punto a punto (dos routers) el broadcast no sirve de nada, así que se ahorran dos direcciones respecto a un `/30`.

**3.** De mayor a menor, para que no queden huecos:

| Departamento | Necesita | Prefijo | Red | Equipos |
|---|---|---|---|---|
| A | 100 | `/25` | `10.30.0.0/25` | 126 |
| B | 50 | `/26` | `10.30.0.128/26` | 62 |
| C | 20 | `/27` | `10.30.0.192/27` | 30 |

Sobra `10.30.0.224/27` para crecer. Repartir redes de distinto tamaño así se llama **VLSM**.

**4.**
```bash
ip2num() { local a b c d; IFS=. read -r a b c d <<<"$1"; echo $(( (a << 24) | (b << 16) | (c << 8) | d )); }
misma_red() {
  local m=$(( (0xFFFFFFFF << (32 - $3)) & 0xFFFFFFFF ))
  if (( ($(ip2num "$1") & m) == ($(ip2num "$2") & m) )); then echo "misma red"; else echo "redes distintas"; fi
}
misma_red 10.10.1.20 10.10.1.200 25    # redes distintas
misma_red 10.10.1.20 10.10.1.100 25    # misma red
```
Es exactamente la operación que hace el kernel: un AND entre la dirección y la máscara.
