# 10 · Compose: todo el stack en un archivo

> **Objetivo:** describir la app + Redis en un `compose.yaml` y manejar el stack completo con un comando, usando `podman-compose`. Si vienes de Docker, aquí estás en casa.

**Tiempo:** 20 min · **Conceptos:** `compose.yaml`, servicios, `build`, `depends_on`, `healthcheck`, volúmenes y red de proyecto, `up`/`down`/`ps`/`logs`/`exec`/`build`

**Requisito:** el puerto 5000 libre (borra `lab-pod` si aún existe: `podman pod rm -f lab-pod`).

> 📁 **Este ejercicio se hace dentro de su carpeta.** Todos los comandos, desde el paso 2 hasta la limpieza, asumen que estás en `exercises/10-compose/`. Al terminar, la limpieza te devuelve a `podman/` con `cd ../..` (`..` es la carpeta de arriba: sube dos niveles). Si te pierdes: `pwd` te dice dónde estás. Aquí tiene sentido: `podman-compose` busca `compose.yaml` (y `.env`) **en la carpeta actual**.

![Compose](../../docs/assets/diagrams/compose.svg)

## Dos formas de usar Compose con Podman

| | `podman-compose` | `podman compose` |
|---|---|---|
| Qué es | Script de Python que traduce compose → comandos `podman` | Un *wrapper* que llama a un proveedor externo |
| Proveedor | Él mismo | `docker-compose` o `podman-compose` (el que encuentre) |
| En este lab | ✅ Lo usamos | Funciona igual si tienes un proveedor |

> 🐳 **En Docker era…** `docker compose up -d`. El archivo `compose.yaml` es el **mismo formato**. Diferencia: `podman-compose` mete los contenedores del proyecto en un **pod** por defecto.

## Antes de empezar

```console
$ bash exercises/10-compose/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Lee el compose

[`compose.yaml`](compose.yaml) (completo):

```yaml
name: lab-compose

services:
  redis:
    image: docker.io/library/redis:8-alpine
    command: ["redis-server", "--appendonly", "yes"]
    volumes:
      - redis-data:/data
    labels:
      lab: podman-lab
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 5s
      retries: 5

  app:
    build:
      context: ../06-containerfile/app
    image: localhost/lab-app:compose
    ports:
      - "5000:5000"
    environment:
      REDIS_HOST: redis          # ← el nombre del servicio funciona como hostname
      APP_COLOR: "#b45309"
    depends_on:
      - redis
    labels:
      lab: podman-lab
    restart: unless-stopped

volumes:
  redis-data:
```

- `name:` el nombre del **proyecto**: prefija contenedores, red y volúmenes.
- `build:` construye la imagen desde el Containerfile del ejercicio 06.
- `REDIS_HOST: redis`: Compose crea una red con DNS donde cada **servicio** es un nombre.
- `APP_COLOR`: el color de fondo de la app (lo cambiarás en el paso 7).
- `labels: lab: podman-lab`: la etiqueta que usa `scripts/cleanup.sh` para encontrar lo del lab.
- `restart: unless-stopped`: reiniciar el contenedor si se cae (recuerda el aviso del ejercicio 02: sin systemd, no sobrevive a un reinicio de la máquina).
- `healthcheck`: igual que `--health-cmd` del ejercicio 05; `podman-compose ps` mostrará `(healthy)`.

### Paso 2 — Levanta el stack

```console
$ cd exercises/10-compose
$ podman-compose up -d
STEP 1/5: FROM docker.io/library/python:3.13-alpine AS build
...
Successfully tagged localhost/lab-app:compose
lab-compose_redis_1
lab-compose_app_1
```

### Paso 3 — Mira qué creó

```console
$ podman-compose ps
CONTAINER ID  IMAGE                             STATUS                  PORTS                   NAMES
e4d7b0e9904c  docker.io/library/redis:8-alpine  Up 7 seconds (healthy)  6379/tcp                lab-compose_redis_1
d69256dd0675  localhost/lab-app:compose         Up 6 seconds            0.0.0.0:5000->5000/tcp  lab-compose_app_1
$ podman pod ps
POD ID        NAME             STATUS   CREATED        # OF CONTAINERS
4c63f57864f8  pod_lab-compose  Running  8 seconds ago  2
$ podman network ls --filter name=lab-compose
NETWORK ID    NAME                 DRIVER
d3bee848b6d6  lab-compose_default  bridge
$ podman volume ls --filter name=lab-compose
DRIVER      VOLUME NAME
local       lab-compose_redis-data
```

Todo lo de los ejercicios 04–08 (puertos, volumen, red con DNS, pod) ¡en un archivo!

### Paso 4 — Úsalo

```console
$ curl -s localhost:5000 | grep Visitas
<p>Visitas: <b>1</b></p>
$ podman-compose logs --tail 2 app
::ffff:10.89.1.3 - - [27/Nov/2026:00:58:05 +0000] "GET / HTTP/1.1" 200 317 "-" "curl/8.18.0"
$ podman-compose exec redis redis-cli get visitas
"1"
```

```anatomia
podman-compose exec redis redis-cli get visitas
podman-compose exec → ejecuta un comando en un contenedor **del stack**…
redis → …elegido por el nombre del **servicio** en `compose.yaml`, sin saber el del contenedor (`lab-compose_redis_1`)
redis-cli → el programa que corre dentro…
get visitas → …con sus argumentos: lee la clave `visitas`
```

`logs -f` para seguir en vivo.

### Paso 5 — Down / up: los datos persisten

```console
$ podman-compose down
$ podman volume ls --filter name=lab-compose
local       lab-compose_redis-data
$ podman-compose up -d
$ curl -s localhost:5000 | grep Visitas
<p>Visitas: <b>2</b></p>
```

`down` borra contenedores, pod y red, pero **no** los volúmenes. `down -v` sí los borra.

### Paso 6 — Cambia el código y reconstruye

Edita `../06-containerfile/app/app.py` (cambia el título del `<h1>`) y:

```console
$ podman-compose up -d --build
```

Solo se rehace la capa de `app.py` (caché, ¿recuerdas?) y se recrea el servicio `app`.

### Paso 7 — Escala la configuración con variables

Compose lee un archivo `.env` junto al `compose.yaml`. Crea uno:

```console
$ echo 'APP_COLOR=#7c3aed' > .env
```

y en `compose.yaml` cambia `APP_COLOR: "#b45309"` por `APP_COLOR: "${APP_COLOR:-#b45309}"`. Luego `podman-compose up -d` y recarga el navegador.

> 🐚 **Shell · `.env` y `${VAR:-defecto}`:** `echo '…' > .env` crea el archivo con esa línea (con comillas simples el texto llega tal cual). `${APP_COLOR:-#b45309}` es la misma sintaxis que en bash: el valor de `APP_COLOR` o, si no existe, `#b45309`. Pero aquí no la sustituye tu shell sino Compose, al leer el archivo. Ver [00b, paso 5](../00b-shell/README.md).

## Verifica

Deja el stack levantado. Desde la carpeta del ejercicio:

```console
$ bash check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐⭐⭐ Añade un tercer servicio `web`: nginx en el puerto 8080 que haga de **proxy inverso** hacia `app:5000`, y quita entonces el `ports:` de `app`.
2. ⭐⭐ Haz que `app` espere a que Redis esté **sano** (`depends_on` con `condition: service_healthy`).
3. ⭐ Usa `podman-compose --in-pod false up -d`. ¿Qué cambia en `podman pod ps`?
4. ⭐⭐ ¿Puedes generar YAML de Kubernetes a partir del stack de compose?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** El servicio nuevo necesita imagen de nginx, `ports:` y un `volumes:` que monte **tu** `default.conf` (como en el reto 04.3). En esa config, `proxy_pass` apunta al **nombre del servicio**.
- **2.** Para que Compose sepa si Redis está "sano", Redis necesita un `healthcheck:` (por ejemplo, `redis-cli ping`). Después, `depends_on` en su forma larga.
- **3.** Haz `podman-compose down` y compara `podman pod ps` antes y después. ¿Siguen hablándose `app` y `redis`?
- **4.** ¿En qué pod vive el stack? Mira `podman pod ps` y recuerda el ejercicio 09.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** En `default.conf`: `server { listen 80; location / { proxy_pass http://app:5000; } }`. La solución completa está en `solution/compose.proxy.yaml`.
- **2.** En `redis`: `healthcheck: {test: ["CMD", "redis-cli", "ping"], interval: 5s}`. En `app`: `depends_on: {redis: {condition: service_healthy}}`.
- **3.** Sin pod, cada servicio es un contenedor suelto en la red `lab-compose_default`, y el DNS sigue funcionando porque lo da la red.
- **4.** `podman kube generate pod_lab-compose`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ podman-compose down -v
$ rm -f .env
$ podman rmi localhost/lab-app:compose
$ cd ../..
```

Si en el paso 6 cambiaste el título en `app.py`, puedes dejarlo así: no afecta a los siguientes ejercicios (usan `localhost/lab-app:1.0`, ya construida).

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `podman-compose up -d [--build]` | Crear/arrancar el stack |
| `podman-compose ps` / `logs [-f] [svc]` | Estado / logs |
| `podman-compose exec SVC cmd` | Entrar a un servicio |
| `podman-compose stop` / `start` / `restart` | Ciclo de vida |
| `podman-compose down [-v]` | Bajar (y borrar volúmenes) |
| `podman-compose build` / `pull` | Construir / descargar imágenes |
