# Guía del facilitador

> Para quien imparte el taller: cómo prepararlo, cómo repartir el tiempo, dónde se atasca la gente y qué contestar. Los tiempos son **estimados**: la columna **Real** y las notas de cada edición se rellenan después de impartirlo. Apúntalo mientras la sesión está fresca.

## Antes de la sesión

### Una semana antes

- Envía los requisitos del [README](../../README.md#requisitos) y pide que ejecuten `bash scripts/doctor.sh` y te manden lo que salga en rojo.
- Pregunta quién usa **macOS o Windows**: el taller asume Linux (ver [Si alguien no tiene Linux](#si-alguien-no-tiene-linux)).
- Prueba el taller en una máquina limpia, con la misma distro que el público. Este taller **es seguro en tu propia máquina**: solo crea contenedores y redes `rl-*`, no usa `sudo` y no toca la red del sistema.

```console
$ python3 scripts/test-workshop.py --yes --report /tmp/informe-taller.md
```

Para ver antes qué va a ejecutar, sin ejecutar nada: `python3 scripts/test-workshop.py --dry-run`.

### El día antes

- Pide a los asistentes que **construyan la imagen en casa** (es el paso 2 del 00b; ocupa unos 190 MB). Con 20 personas descargando paquetes a la vez, el wifi de la sala es el cuello de botella:

```console
$ cd redes-linux
$ podman build -t localhost/rl-net:1 rl-net/
```

- Después de eso, el taller funciona **sin internet**: los equipos no tienen salida y no se descarga nada más.
- Si cambiaste algún Markdown, regenera la guía: `python3 scripts/build-docs.py`.

### Al empezar

- `doctor.sh` en verde en todas las máquinas, y `podman image exists localhost/rl-net:1 && echo ok`.
- Explica las convenciones del [README](../../README.md#convenciones) en 2 minutos: se trabaja desde `redes-linux/`, todo lleva el prefijo `rl-`, cada ejercicio empieza con `check.sh --pre` y termina con `check.sh`, y los retos tienen dificultad y dos pistas antes de la solución.
- Ten a mano una pizarra: dibujar la red de cada ejercicio (equipos, switches, IPs) ahorra más tiempo que cualquier explicación.

## Agenda

| Sesión | Módulos | Estimado | Si falta tiempo |
|---|---|---|---|
| 1 · Fundamentos | 00, 00b, 01–04 | 2 h 45 min + pausa | 00 como lectura previa; el paso 6 del 02 (dividir en subredes) puede quedar como tarea |
| 2 · Transporte y servicios | 05–10 (bloque 2) | 3 h 35 min + pausa | Los pasos de PMTUD del 05 (5 y 6) y el TIME-WAIT del 06 (paso 5) se pueden contar en la pizarra; los retos del 08–10, como tarea |
| 3 · Avanzado y reto | 11–15 (bloques 3 y 4) | 3 h 50 min + pausa | El 12 como demostración en pantalla; las averías 2–5 del 14 como tarea; el reto 15 se termina en casa (`escenario.sh sede1` lo deja listo para empezar) |

Pausa de 10 minutos después del 02: es el ejercicio más "de papel" y el 03 vuelve a la práctica. En la sesión 2, después del 07: el 08–10 son servicios y se agradece llegar con la cabeza fresca.

La sesión 2 empieza donde terminó la 1. Si alguien no la terminó o reinició, `bash scripts/escenario.sh 04` lo pone al día en segundos: no lo hagas repetir el 03 y el 04.

En la sesión 3, la pausa va después del 12: el 11 y el 12 son de capa 2 e IPv6, y del 13 al 15 todo gira alrededor de las dos sedes. Los ejercicios de esta sesión no dependen de haber terminado el anterior: cada uno empieza con el `escenario.sh` que dice su «Antes de empezar» (el 12 no necesita ninguno).

## Por módulo

| Módulo | Estimado | Real | Dónde se atasca la gente | Qué hacer |
|---|---|---|---|---|
| 00 · Conceptos | 15 min | | Quieren entender todo el modelo OSI antes de seguir | Leerlo juntos; insistir en que se vuelve a él en cada ejercicio |
| 00b · Laboratorio | 20 min | | La imagen no está construida; confundir "estar dentro del equipo" (`pc1:/#`) con su terminal | Construirla el día antes; señalar el prompt cada vez que alguien se pierda |
| 01 · Tu máquina | 25 min | | Las salidas no se parecen a las del enunciado (otra distro, VPN, Docker, WiFi); miedo a enseñar sus IPs | Las del enunciado son de ejemplo: lo que cuenta es saber leerlas. `respuestas.txt` no sale de su máquina |
| 02 · Subredes | 35 min | | Binario y prefijos que no son múltiplo de 8 (`/26`, `/20`) | Hacer uno en la pizarra con la tabla del paso 3; `ipcalc` solo para comprobar |
| 03 · Capa 2 | 35 min | | El `.pcap` vacío (falta `-U`); no ver el ARP porque la MAC ya estaba en la tabla | [Troubleshooting](troubleshooting.md); `ip neigh flush dev eth0` antes de repetir |
| 04 · Router | 40 min | | Esperan que el ping funcione al poner la ruta (paso 3) o el reenvío (paso 5) | Es a propósito: el ejercicio enseña a buscar dónde se pierde el paquete. Preguntar "¿dónde miramos ahora?" antes de dar la respuesta |
| 05 · ICMP y MTU | 30 min | | Las cuentas del tamaño (`-s 1472` + 28 = 1500); no ver el *Frag needed* porque la MTU ya estaba en la caché | Escribir en la pizarra 20 (IP) + 8 (ICMP) + datos; `ip route flush cache` antes de repetir |
| 06 · TCP y UDP | 35 min | | Leer los `Flags` de tcpdump (`S`, `S.`, `.`, `P.`, `F.`, `R.`) | Dibujar el saludo en tres pasos con el diagrama del ejercicio y marcar cada línea de la captura sobre él |
| 07 · NAT | 40 min | | El ping falla tras recrear el router (MAC vieja en la caché de `pc1`); la sintaxis de `nft` con sus llaves y comillas | El paso 1 lo explica: es un buen momento para repasar ARP. Copiar los `nft` del README tal cual, comillas incluidas |
| 08 · DHCP | 30 min | | `udhcpc` sin `-n` se queda intentándolo para siempre si el servidor no está | `Ctrl+C`, comprobar con `ss -ulnp` en el router; el retraso de 3 s del Offer es normal (el ping de comprobación) |
| 09 · DNS | 40 min | | Confundir el autoritativo con el resolvedor; `pkill dnsmasq` en el router mata también el DHCP | La tabla del principio del ejercicio, en la pizarra; [troubleshooting](troubleshooting.md) tiene cómo arrancar los dos |
| 10 · HTTP y TLS | 40 min | | Creer que `-k` "arregla" el certificado; no entender por qué la IP falla y el nombre no | Insistir en las tres comprobaciones del paso 8 (firma, fechas, nombre); el reto 3 (CA propia) es el que más preguntas genera |
| 11 · IPv6 | 40 min | | Que `pc2` no se ponga dirección SLAAC (Podman apaga `autoconf`, y en `pc2` es a propósito); olvidar el `%eth0` de las direcciones `fe80::`; las primeras respuestas tardan por el DAD | Señalar la comparación `pc1`/`pc2` del paso 4 antes de que pregunten; [troubleshooting](troubleshooting.md) |
| 12 · La red a mano | 45 min | | `ip netns exec` falla (*mount of /sys failed*); un `tcpdump &` dentro de la sesión de la caja muere al volver al prompt; confundir puerto trunk y de acceso | Es a propósito: el script `ns` del paso 1 lo resuelve. Capturar con `podman exec -d`. Dibujar el switch con sus puertos y qué VLAN lleva cada uno |
| 13 · OSPF | 40 min | | `podman exec` colgado al arrancar FRR (salida sin redirigir); usar `frrinit.sh restart` y romper FRR; impacientarse antes de que suba la adyacencia | Copiar el arranque del paso 3 tal cual; cambios con `vtysh`, nunca reiniciando. Si alguien rompe FRR, `escenario.sh 13` |
| 14 · Rendimiento y diagnóstico | 45 min | | Medidas absurdas (decenas de Gbit/s con `netem` y pérdida) por la MTU de 65520; en las averías, saltar a la capa que creen culpable | El paso 1 lo explica: volver a él. Obligar a decir en voz alta qué capa se comprueba y con qué comando antes de tocar nada |
| 15 · Reto: la sede 2 | 60 min | | No saber por dónde empezar; montar el DNS antes de que OSPF funcione y perderse; olvidar `--frr` al crear `router2` | La tabla del paso 3 es el orden: una fila cada vez, comprobada. El `check.sh` está agrupado por capas y su primera línea roja dice dónde mirar |

## Errores típicos

- **Ejecutar fuera de `redes-linux/`.** Los scripts se llaman con rutas relativas (`bash scripts/…`). Si dice *No such file or directory*, `pwd`.
- **Escribir dentro del equipo lo que era para fuera**, o al revés: `bash scripts/equipo.sh` dentro de `pc1:/#` no existe; `ip addr add` en su terminal intenta cambiar **su** máquina (y falla sin `sudo`, por suerte).
- **Reiniciar a mitad del bloque** (o `podman restart`): los equipos pierden IPs, rutas y servicios. `bash scripts/escenario.sh NN` (del `03` al `11`, y el `13`) los deja como al final de ese ejercicio, y `escenario.sh sede1` prepara el reto 15.
- **Saltarse el `check.sh --pre`** en los bloques 2 y 3: cada ejercicio parte del anterior, y el `--pre` dice exactamente qué falta y qué `escenario.sh` lo arregla.
- **Confundir *Network unreachable* con *100% packet loss*.** Tienen la tabla en [troubleshooting](troubleshooting.md); vale la pena dibujarla una vez para todos en el 04.
- **El aviso `rootless netns … permission denied`** al borrar el último equipo. Es inofensivo ([troubleshooting](troubleshooting.md)).

## Herramientas

| Comando | Para qué |
|---|---|
| `bash scripts/doctor.sh` | ¿La máquina está lista para el taller? |
| `bash exercises/NN-*/check.sh --pre` | ¿Puedo empezar este ejercicio? Dice qué estorba y cómo quitarlo |
| `bash exercises/NN-*/check.sh` | ¿Terminé el ejercicio? |
| `bash scripts/topologia.sh` | Ver la red de alguien de un vistazo, sin entrar en cada equipo |
| `bash scripts/escenario.sh NN` (`03`…`11`, `13`, `sede1`) | Poner a alguien al día: deja la red como al final de ese ejercicio (`sede1`: la base del reto 15) |
| `bash exercises/15-reto-sede2/solution/sede2.sh` | Montar la sede 2 de la solución, para enseñarla o para comparar |
| `bash scripts/cleanup.sh -y` | Borrar todo lo del taller (`rl-*`) para empezar de cero |
| `python3 scripts/test-workshop.py` | Ejecutar el taller de forma automática |

## Preguntas que suelen salir

- **¿Por qué contenedores y no máquinas virtuales?** Porque un contenedor de red arranca en un segundo y ocupa unos pocos MB de memoria: puedes tener diez equipos en un portátil. Para la red, un contenedor con su propia pila es igual que un equipo de verdad.
- **¿Esto es como un router "de verdad"?** Sí, en lo que importa: muchos routers y firewalls comerciales son un Linux por dentro, y hacen exactamente lo que haces en el 04 (rutas, `ip_forward`). Lo que cambia es la interfaz de gestión.
- **¿Por qué la `.254` para el router y no la `.1`?** Es una convención, como la `.1`. En el taller usamos la `.254` para que se note que es una elección, no una regla.
- **¿Por qué el TTL empieza en 64?** Es el valor por defecto de Linux y macOS; Windows usa 128 y muchos equipos de red, 255. Por eso el TTL que ves da una pista del sistema del otro lado.
- **¿El NAT me protege?** No por sí solo: solo hace que desde fuera no se sepa a qué IP interna dirigirse. El reto del 07 lo demuestra con una ruta en `web`. Lo que protege es un firewall con estado (el último reto del 07).
- **¿Por qué dnsmasq y no BIND o ISC DHCP?** Porque hace DHCP y DNS con un archivo de diez líneas, y es lo que llevan muchos routers domésticos. Los conceptos (pool, préstamo, zona, reenvío, caché) son los mismos en cualquier servidor.
- **¿Por qué TLS no cifra el nombre del sitio?** El servidor lo necesita antes de cifrar, para elegir el certificado. Existe una extensión para cifrarlo, ECH, que los navegadores van adoptando (solución del reto 4 del 10).
- **¿Por qué OSPF y no BGP?** OSPF es para dentro de una organización: todos los routers se fían unos de otros y conocen el mapa entero. BGP es para conectar organizaciones (es el protocolo de internet entre proveedores) y decide por políticas, no por el camino más corto. FRR hace los dos; los conceptos de vecinos, anuncios y convergencia son los mismos.
- **¿Puedo ver el tráfico de los switches desde mi máquina?** Sí, con `podman unshare --rootless-netns tcpdump -ni BRIDGE` si tienes `tcpdump` instalado. El nombre del bridge se saca como en el ejercicio 03, paso 7.

## Si alguien no tiene Linux

En macOS y Windows, Podman corre dentro de una máquina virtual Linux: `podman machine init && podman machine start`. Los ejercicios 00b y del 02 al 15 pasan todos dentro de los equipos y deberían funcionar igual. El 01 describe **tu** máquina con comandos de Linux (`ip`, `ss`, `resolvectl`): en macOS o Windows, hazlo dentro de `podman machine ssh` o en pareja con alguien que tenga Linux.

Esta parte no se ha probado en una sesión real: si alguien la hace, apunta qué falló.

## Después de la sesión

1. Rellena la columna **Real** de la tabla de módulos y añade una entrada en las notas de ediciones.
2. Pasa una encuesta de 3 preguntas: ¿qué módulo te costó más?, ¿qué faltó explicar?, ¿lo recomendarías?
3. Lo que haya que cambiar va a una revisión nueva en `docs/revisiones/` (en la raíz del repo).

## Notas de ediciones

Todavía no se ha impartido.
