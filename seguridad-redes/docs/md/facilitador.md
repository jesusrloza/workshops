# Guía del facilitador

> Para quien imparte el taller: cómo prepararlo, cómo repartir el tiempo y dónde se atasca la gente. Los tiempos son **estimados**: la columna **Real** se rellena después de impartirlo.

## Antes de la sesión

- El requisito es **Redes Linux** (al menos hasta el 10): el taller parte de su oficina y no vuelve a explicar `ip`, `nft` básico ni NAT.
- Pide que construyan **las dos imágenes en casa** (~400 MB en total). Después, el taller funciona sin internet:

```console
$ podman build -t localhost/rl-net:1 redes-linux/rl-net/
$ podman build -t localhost/rl-sec:1 seguridad-redes/rl-sec/
```

- Prueba el taller en una máquina limpia. Es seguro en tu propia máquina: solo crea contenedores y redes `rl-*` y no usa `sudo`.

```console
$ python3 scripts/test-workshop.py --yes --report /tmp/informe-seguridad.md
```

- **Lee en voz alta la regla de ética** del [00](00-conceptos.md#ética-y-ley) al empezar, y deja claro que el laboratorio está pensado para no tener que salir de él.

## Tiempos

| Bloque | Estimado | Real |
|---|---|---|
| 00 · Conceptos y ética | 15 min | |
| 01 · Reconocimiento | 40 min | |
| 02 · Firewall de host | 40 min | |
| 03 · Firewall por zonas | 45 min | |
| 04 · Publicar servicios con DNAT | 40 min | |
| 05 · conntrack, límites de tasa y logs | 55 min | |
| 06 · SSH a fondo | 70 min | |
| 07 · TLS y PKI | 50 min | |
| 08 · VPN con WireGuard | 70 min | |
| 09 · IPsec entre sedes | 60 min | |
| 10 · Proxy y proxy inverso | 55 min | |
| 11 · IDS con Suricata | 45 min | |
| 12 · Análisis de tráfico con tshark | 45 min | |
| 13 · Fallos en la LAN | 45 min | |
| 14 · Segmentación y zero trust | 40 min | |
| 15 · Reto: un administrador en la sede 2 | 75 min | |

## Dónde se atasca la gente

- **01, paso 3:** los "256 equipos vivos" desconciertan. Es a propósito: deja que lo piensen antes de enseñar `--reason`.
- **01:** la IP de `pc3` cambia en cada máquina (DHCP). Que la sustituyan donde la guía pone `10.10.1.136`.
- **02, paso 4:** quien pone `policy drop` antes de las reglas no rompe nada aquí (`podman exec` no pasa por la red), pero en un servidor por SSH se quedaría fuera. Merece un minuto.
- **03, paso 3:** el mapa (`iifname . oifname vmap`) es lo nuevo. Dibujar la tabla del paso 1 en la pizarra y señalar que cada casilla es un elemento ayuda más que leer la sintaxis.
- **03, paso 5:** los «10 equipos vivos» del final se confunden con un fallo del firewall. No lo es: es el DNAT del 01, y queda para el 04.
- **04, paso 2:** el *handle* puede no ser el 4 si la persona montó el NAT a mano en Redes Linux 07. Que lean el suyo en el `nft -a`.
- **04, paso 5:** el hairpin funciona sin SNAT solo porque `pc1` y `srv` están en redes distintas. Si preguntan por qué en otros sitios hace falta SNAT, es el momento de dibujar la respuesta directa dentro de una misma LAN.
- **05, paso 6:** que la conexión abierta del atacante siga funcionando después del bloqueo sorprende. Es el momento de volver a la primera regla de la cadena: `established` se acepta antes que nada.
- **05:** los *handles* (`replace … handle 9`) dependen de cómo se llegó al ejercicio. Que siempre lean el suyo con `nft -a`.
- **06, paso 3:** `Host key verification failed` parece un error de la clave de `ana`, y es lo contrario: es el cliente desconfiando del servidor. Merece explicar los dos sentidos de la autenticación antes de seguir.
- **06, paso 6:** el `administratively prohibited` de `ssh -J` es a propósito (lo frena `PermitOpen`). Si alguien abre `PermitOpen any` para arreglarlo, pregúntale qué acaba de permitir.
- **07, paso 3:** quien genera la clave del servidor en la CA y la copia después pierde la idea central. Insistir: la clave privada nace y muere en su equipo; lo que viaja es la petición.
- **07, paso 4:** el error cambia de `self-signed` a `unable to get local issuer`. Pedir que lo lean en voz alta ayuda a ver que es progreso.
- **13, paso 2:** no dejes que lean `averias.sh` antes de tiempo: el ejercicio es diagnosticar sin saber la causa. Si alguien se pierde, que compare la tabla ARP con la del paso 1.
- **13, paso 6:** el switch vive en el espacio de red de Podman, no en un contenedor: `cleanup.sh` y `escenario.sh` lo borran. Sin `nft` en la máquina (paquete `nftables`) el paso no se puede hacer; el check `--pre` lo avisa.
- **15:** si el firewall de `router2` corta IKE o ESP, se cae el túnel y con él casi todo el check. Que miren primero `swanctl --list-sas` en `router2` y `pc4 → srv` con `ping`, y que no pasen de la primera fila del paso 3 hasta que funcione.
- **Capturas que no se paran** (Ubuntu, AppArmor): ver [problemas frecuentes](troubleshooting.md#pkill-tcpdump-no-para-la-captura).
