# 08 · Pods: varios contenedores, un mismo "localhost"

> **Objetivo:** usar la característica estrella de Podman: los **pods**. Agrupar la app y Redis para que compartan red (se hablan por `127.0.0.1`), ciclo de vida y puertos, igual que en Kubernetes.

**Tiempo:** 20 min · **Conceptos:** `pod create/ps/inspect/top/stats/stop/start/rm`, contenedor *infra*, `--pod`, `--pod new:`, namespaces compartidos

**Requisito:** `localhost/lab-app:1.0` del ejercicio 06.

![Anatomía de un pod](../../docs/assets/diagrams/pod.svg)

## ¿Qué es un pod?

Un **pod** es un grupo de contenedores que comparten ciertos *namespaces* de Linux — sobre todo el de **red**. Para ellos es como estar en la misma máquina:

- Comparten **IP y puertos**: la app llega a Redis en `127.0.0.1:6379`.
- Los puertos se publican **en el pod**, no en cada contenedor.
- Se arrancan, detienen y borran **juntos**.
- Un pequeño contenedor **infra** (`catatonit`) mantiene vivos los namespaces aunque los demás se reinicien.

> 🐳 **En Docker era…** no existe. Docker no tiene pods; lo más parecido es `--network container:otro`. Los pods vienen del mundo **Kubernetes**, y Podman los trae a tu laptop — por eso en el ejercicio 09 podrás convertirlos a YAML de Kubernetes.

## Antes de empezar

```console
$ bash exercises/08-pods/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Crea un pod

```console
$ podman pod create --name lab-pod -p 5000:5000
c5a23d39263f...
$ podman pod ps
POD ID        NAME     STATUS   CREATED        INFRA ID      # OF CONTAINERS
c5a23d39263f  lab-pod  Created  2 seconds ago  2ede18e37e2a  1
```

```anatomia
podman pod create --name lab-pod -p 5000:5000
podman pod create → crea un pod vacío: un grupo de contenedores que compartirán red (y `localhost`)
--name lab-pod → su nombre, para meter contenedores con `--pod lab-pod`
-p 5000:5000 → publica el puerto **en el pod**, no en cada contenedor: `puerto-en-tu-máquina:puerto-en-el-pod`
```

Ya tiene **1** contenedor: el *infra*, que mantiene la red del pod viva aunque los demás se reinicien.

### Paso 2 — Mete Redis y la app en el pod

```console
$ podman run -d --pod lab-pod --name lab-pod-redis docker.io/library/redis:8-alpine
$ podman run -d --pod lab-pod --name lab-pod-app -e REDIS_HOST=127.0.0.1 localhost/lab-app:1.0
$ curl -s localhost:5000 | grep Visitas
<p>Visitas: <b>1</b></p>
```

```anatomia
podman run -d --pod lab-pod --name lab-pod-app -e REDIS_HOST=127.0.0.1 localhost/lab-app:1.0
-d → en segundo plano
--pod lab-pod → dentro del pod: comparte su red con Redis. Sin `-p`: los puertos ya los publica el pod
--name lab-pod-app → su nombre
-e REDIS_HOST=127.0.0.1 → una variable de entorno para la app: Redis está en **localhost**, porque dentro del pod todos comparten la misma interfaz de red
localhost/lab-app:1.0 → la imagen que construiste en el 06
```

¡localhost! No hizo falta red propia ni DNS.

### Paso 3 — Observa el pod

```console
$ podman ps --pod --format '{{.Names}}\t{{.Status}}\t{{.PodName}}'
c5a23d39263f-infra  Up 3 seconds  lab-pod
lab-pod-redis       Up 3 seconds  lab-pod
lab-pod-app         Up 3 seconds  lab-pod
$ podman pod top lab-pod
USER   PID  PPID  %CPU   ELAPSED  TTY  TIME  COMMAND
0      1    0     0.000  3.3s     ?    0s    /catatonit -P
redis  1    0     0.000  3.3s     ?    0s    redis-server *:6379
app    1    0     0.000  3.3s     ?    0s    /venv/bin/python /venv/bin/gunicorn --bind [::]:5000 ...
$ podman pod stats --no-stream lab-pod
```

Cada contenedor tiene su **propio** PID 1 (no comparten procesos), pero sí red y hostname:

```console
$ podman exec lab-pod-app hostname
lab-pod
$ podman exec lab-pod-redis hostname
lab-pod
```

### Paso 4 — Comprueba que comparten red

```console
$ podman exec lab-pod-redis wget -qO- 127.0.0.1:5000/health
{"host":"lab-pod","redis":"127.0.0.1","status":"ok"}
```

¡Desde el contenedor de **Redis** llegas a la **app** por localhost!

> 🐚 **Shell · `wget -qO- URL`:** la imagen de Redis no trae `curl`, pero sí `wget` (de BusyBox). `-O-` manda lo descargado a la pantalla en vez de a un archivo y `-q` quita los mensajes: es el equivalente de `curl -s URL`.

### Paso 5 — Ciclo de vida conjunto

```console
$ podman pod stop lab-pod
$ podman pod ps
POD ID        NAME     STATUS   CREATED        INFRA ID      # OF CONTAINERS
c5a23d39263f  lab-pod  Exited   1 minute ago   2ede18e37e2a  3
$ podman pod start lab-pod
$ curl -s localhost:5000 | grep Visitas
<p>Visitas: <b>2</b></p>
```

El contador siguió: los contenedores no se borraron, solo se detuvieron (y Redis guarda sus datos al apagarse).

### Paso 6 — No puedes publicar puertos en un contenedor del pod

```console
$ podman run -d --pod lab-pod -p 6379:6379 docker.io/library/redis:8-alpine
Error: invalid config provided: published or exposed ports must be defined when the pod is created: network cannot be configured when it is shared with a pod
```

Los puertos son del pod. Si necesitas otro, tienes que recrear el pod (o, mejor, definirlo en YAML — ejercicio 09).

### Paso 7 — Atajo: crear pod y contenedor a la vez

```console
$ podman run -d --pod new:lab-pod2 -p 8090:80 --name lab-pod2-web docker.io/library/nginx:1.29-alpine
$ podman pod ps --format '{{.Name}} {{.NumberOfContainers}}'
lab-pod2 2
lab-pod 3
$ podman pod rm -f lab-pod2
```

## Verifica

Deja `lab-pod` corriendo con `lab-pod-redis` y `lab-pod-app`:

```console
$ bash exercises/08-pods/check.sh
```

**No lo borres todavía:** el ejercicio 09 lo convierte en YAML de Kubernetes.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐⭐ Añade un tercer contenedor al pod que cada 5 segundos haga `wget` a la app por localhost (un "generador de tráfico") y mira cómo sube el contador.
2. ⭐⭐ Crea un pod **sin** contenedor infra (`--infra=false`). ¿Qué pasa si intentas publicar un puerto?
3. ⭐ Muestra solo los nombres de los contenedores de `lab-pod`.
4. ⭐⭐ ¿Qué namespaces comparte un pod por defecto? Busca `SharedNamespaces` en `podman pod inspect`.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Es el reloj del 02 (`sh -c` + `while`) con `wget` en vez de `echo`. ¿Qué dirección usa un contenedor del pod para llegar a otro? Para ver el contador sin parar: `watch -n 5 "…"`.
- **2.** Intenta crearlo **con** `-p` y lee el error con calma.
- **3.** El paso 3 usaba `--filter pod=…`; combínalo con `--format`.
- **4.** `podman pod inspect lab-pod | less` y busca con `/Shared`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `podman run -d --pod lab-pod --name lab-pod-trafico IMAGEN sh -c 'while true; do wget -qO- 127.0.0.1:5000 >/dev/null; sleep 5; done'`.
- **2.** `podman pod create --name lab-sin-infra --infra=false -p 7000:80` falla: sin infra, ¿quién sostiene la red compartida?
- **3.** `podman ps -a --filter pod=lab-pod --format '{{.Names}}'`.
- **4.** `podman pod inspect -f '{{.SharedNamespaces}}' lab-pod`. ¿Está `pid` en la lista?

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza (después del ejercicio 09)

```console
$ podman pod rm -f lab-pod
```

`pod rm -f` borra el pod **y todos** sus contenedores.

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `podman pod create --name P -p H:C` | Crear pod (los puertos van aquí) |
| `podman run --pod P ...` | Meter un contenedor en el pod |
| `podman run --pod new:P ...` | Crear pod + contenedor |
| `podman pod ps` / `ps --pod` | Listar pods / contenedores con su pod |
| `podman pod top/stats/inspect P` | Observar |
| `podman pod stop/start/restart P` | Ciclo de vida conjunto |
| `podman pod rm -f P` | Borrar pod y contenedores |
