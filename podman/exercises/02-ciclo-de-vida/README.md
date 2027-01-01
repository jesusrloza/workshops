# 02 · Ciclo de vida de un contenedor

> **Objetivo:** correr contenedores en segundo plano, leer sus logs, ejecutar comandos dentro, detenerlos/reiniciarlos e inspeccionarlos.

**Tiempo:** 20 min · **Conceptos:** `run -d`, `logs`, `exec`, `stop`/`start`/`restart`/`kill`, `inspect --format`, `top`, `stats`, `--init`, políticas de reinicio

![Estados de un contenedor](../../docs/assets/diagrams/lifecycle.svg)

## Antes de empezar

```console
$ bash exercises/02-ciclo-de-vida/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Un contenedor en segundo plano

Vamos a crear un "reloj" que imprime la hora cada 2 segundos:

```console
$ podman run -d --name lab-reloj docker.io/library/alpine:3.22 \
    sh -c 'while true; do echo "tic $(date +%T)"; sleep 2; done'
4f2a9c1e7b3d...
```

`-d` (*detach*) lo deja corriendo en segundo plano y te imprime el ID completo.

```anatomia
podman run -d --name lab-reloj docker.io/library/alpine:3.22 sh -c 'while true; do echo "tic $(date +%T)"; sleep 2; done'
-d                                → *detach*: corre en segundo plano y te devuelve la terminal
--name lab-reloj                  → el nombre para referirte a él (si no, Podman inventa uno)
docker.io/library/alpine:3.22     → la imagen. Lo que va **antes** son opciones de Podman…
sh -c                             → …y lo que va **después**, el comando que ejecuta el contenedor: una shell…
'while true; do echo "tic $(date +%T)"; sleep 2; done' → …con este mini-script, entre comillas **simples** para que lo interprete la shell del contenedor
```

> 🐚 **Shell · `sh -c '…'`, bucles y comillas:** un contenedor ejecuta **un** programa; con `sh -c` le pasamos a la shell del contenedor un mini-script. `while true; do …; done` repite para siempre, `;` separa comandos y `$(date +%T)` se sustituye por la hora. Las comillas **simples** son imprescindibles: con dobles, tu shell calcularía la hora una sola vez, antes de lanzar el contenedor, y el reloj se congelaría. El `\` al final de la primera línea significa que el comando sigue abajo. Ver [00b, pasos 6, 8 y 10](../00b-shell/README.md).

### Paso 2 — Lee sus logs

```console
$ podman logs lab-reloj
tic 18:50:01
tic 18:50:03
$ podman logs -f --tail 2 lab-reloj
tic 18:50:05
tic 18:50:07
...
```

`-f` sigue la salida en vivo (Ctrl-C para dejar de seguir; **el contenedor sigue corriendo**). `--tail N` muestra solo las últimas N líneas, `-t` añade timestamps.

> 💡 **Tip:** Los "logs" son simplemente lo que el proceso escribe en stdout/stderr. Por eso las apps en contenedores deben loguear a la consola y no a archivos.

### Paso 3 — Ejecuta comandos dentro (`exec`)

```console
$ podman exec lab-reloj ps
PID   USER     TIME  COMMAND
    1 root      0:00 sh -c while true; do echo "tic $(date +%T)"; sleep 2; done
   12 root      0:00 sleep 2
   13 root      0:00 ps
$ podman exec -it lab-reloj sh
/ # ls /
/ # exit
```

`exec` lanza un proceso **adicional** en un contenedor que ya corre. Salir de él (`exit`) no detiene el contenedor, porque no es el PID 1.

> 🐳 **En Docker era…** exactamente igual: `docker exec -it NAME sh`.

### Paso 4 — Mira los procesos y el consumo

```console
$ podman top lab-reloj
USER  PID  PPID  %CPU  ELAPSED  TTY  TIME  COMMAND
root  1    0     0.000 1m0s     ?    0s    sh -c while true; ...
$ podman stats --no-stream lab-reloj
ID            NAME       CPU %   MEM USAGE / LIMIT  MEM %  NET IO   BLOCK IO  PIDS
4f2a9c1e7b3d  lab-reloj  0.05%   1.2MB / 16GB       0.01%  ...      ...       2
```

### Paso 5 — Inspecciona

`inspect` devuelve **todo** sobre el contenedor en JSON (es enorme). Con `--format` extraes lo que te interesa usando plantillas de Go:

```console
$ podman inspect lab-reloj | less
$ podman inspect --format '{{.State.Status}}' lab-reloj
running
$ podman inspect --format '{{.State.Pid}} {{.Config.Cmd}}' lab-reloj
54321 [sh -c while true; do echo "tic $(date +%T)"; sleep 2; done]
$ podman inspect --format '{{.State.StartedAt}}' lab-reloj
```

> 🐚 **Shell · `| less` y las comillas de `--format`:** `| less` muestra la salida página a página: flechas para moverte, **/** para buscar, **q** para salir. La plantilla de `--format` va entre comillas **simples** para que tu shell no toque las llaves ni los `$` que a veces lleva (lo verás en el 07).

> 💡 **Tip:** ¿cómo sabes que el campo se llama `.State.Status` y no `.Status`? Mira el JSON de `inspect`: el camino hasta el valor es el nombre del campo. Lo tienes explicado, con `len`, `range` e `index`, en la [cheat sheet: plantillas `--format`](../../docs/md/cheatsheet.md#plantillas---format).

> 💡 **Tip:** ese PID (`54321`) es el proceso *real* en tu máquina. Haz `ps -o user,pid,cmd -p 54321`: corre como **tu usuario**.

### Paso 6 — Detén y observa algo raro

```console
$ time podman stop lab-reloj
WARN[0010] StopSignal SIGTERM failed to stop container lab-reloj in 10 seconds, resorting to SIGKILL
lab-reloj

real    0m10.2s
```

¿Por qué tardó 10 segundos? `stop` envía **SIGTERM** al PID 1 y espera. Pero el PID 1 en Linux **ignora** las señales para las que no tiene manejador, y nuestro `sh` no tiene ninguno. Tras el *timeout*, Podman manda **SIGKILL**.

Soluciones:

- `podman stop -t 2 lab-reloj` — timeout más corto.
- `podman run --init ...` — Podman pone un mini-init (`catatonit`) como PID 1 que reenvía señales.
- Que la app maneje SIGTERM (`trap 'exit 0' TERM` en un script).

> 🐚 **Shell · `time` y `trap`:** `time CMD` mide cuánto tarda un comando (`real` = tiempo de reloj). `trap 'exit 0' TERM` le dice a la shell "cuando recibas SIGTERM, sal con código 0". Pruébalo: `podman run -d --name lab-trap docker.io/library/alpine:3.22 sh -c 'trap "exit 0" TERM; while true; do sleep 1; done'`, luego `time podman stop lab-trap` (≈1 s y código 0, sin esperar al SIGKILL) y `podman rm lab-trap`.

### Paso 7 — Arranca, reinicia, pausa

```console
$ podman start lab-reloj
$ podman restart lab-reloj
$ podman pause lab-reloj
$ podman ps -a --format '{{.Names}} {{.Status}}'
lab-reloj Paused
$ podman unpause lab-reloj
```

Ojo: un contenedor pausado **no** aparece en `podman ps` (solo los *running*); usa `ps -a`.

`start` reanuda un contenedor **existente**: mismo ID, misma capa escribible, mismo comando. Mira `podman logs lab-reloj`: los logs anteriores siguen ahí.

### Paso 8 — Crea uno bien hecho, con `--init` y política de reinicio

```console
$ podman run -d --name lab-reloj2 --init --restart on-failure \
    docker.io/library/alpine:3.22 sh -c 'while true; do echo "tac $(date +%T)"; sleep 2; done'
$ time podman stop lab-reloj2
lab-reloj2

real    0m0.06s
```

Ahora el `stop` es instantáneo: `catatonit` recibe SIGTERM, lo reenvía y el proceso termina con código **143**. `--restart on-failure` reinicia si el proceso sale con error (código ≠ 0).

> ⚠️ **Cuidado:** Podman **no tiene daemon**. `--restart` funciona mientras exista tu sesión, pero tras **reiniciar la máquina** nadie relanza los contenedores. Para eso se usa systemd (ejercicio 11 · Quadlet).

### Paso 9 — Filtra y formatea `ps`

```console
$ podman ps -a --filter name=lab- --format "table {{.Names}}\t{{.Status}}\t{{.Command}}"
NAMES       STATUS          COMMAND
lab-reloj   Up 2 minutes    sh -c while true;...
lab-reloj2  Exited (143)    sh -c while true;...
```

Códigos de salida útiles: `0` = ok, `1` = error genérico, `137` = muerto por SIGKILL (128+9), `143` = SIGTERM (128+15).

## Verifica

Deja `lab-reloj` **corriendo** y `lab-reloj2` creado con `--init`:

```console
$ bash exercises/02-ciclo-de-vida/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐⭐ Muestra los logs de `lab-reloj` de los últimos 10 segundos.
2. ⭐⭐ Saca, con **un solo** `podman inspect --format`, el nombre, la imagen y el estado de `lab-reloj`.
3. ⭐⭐ Crea un contenedor que salga con código `3` y muestra ese código con `inspect`.
4. ⭐ Mata `lab-reloj` con `podman kill` enviándole `SIGKILL`. ¿Qué código de salida queda? ¿Por qué ese número?
5. ⭐⭐ Borra **todos** los contenedores detenidos con un solo comando.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Busca en `podman logs --help` una opción de tiempo.
- **2.** Una plantilla puede tener varios `{{…}}` separados por espacios. Para encontrar cómo se llama cada campo: [cheat sheet: plantillas `--format`](../../docs/md/cheatsheet.md#plantillas---format).
- **3.** En la shell, `exit 3` termina con ese código; el contenedor necesita `sh -c` para ejecutarlo. ¿Qué campo de `.State` guarda el código?
- **4.** `podman kill --help`: busca cómo elegir la señal. Repasa la tabla de códigos del paso 9.
- **5.** En `podman container --help` hay un subcomando que "poda".

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `--since 10s`.
- **2.** `'{{.Name}} {{.ImageName}} {{.State.Status}}'`.
- **3.** `podman run --name lab-sale3 IMAGEN sh -c 'exit 3'` y luego `--format '{{.State.ExitCode}}'`.
- **4.** `--signal KILL`. El código es 128 + el número de la señal (KILL = 9).
- **5.** `podman container prune`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ podman rm -f lab-reloj lab-reloj2
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `podman run -d --name N IMG cmd` | Corre en segundo plano |
| `podman logs [-f] [--tail N] N` | Ver la salida |
| `podman exec [-it] N cmd` | Ejecutar algo dentro |
| `podman top N` / `stats` | Procesos / consumo |
| `podman inspect --format '{{...}}' N` | Datos concretos |
| `podman stop [-t S] N` | SIGTERM → (timeout) → SIGKILL |
| `podman start` / `restart` / `pause` / `unpause` | Control del estado |
| `podman run --init` | Mini-init como PID 1 |
| `podman rm -f N` | Borrar (forzando si corre) |
