# 03 · Imágenes: buscar, etiquetar, inspeccionar, exportar

> **Objetivo:** entender qué es una imagen por dentro (capas, tags, digests) y manejarlas: buscar, etiquetar, ver su historia, exportarlas a un archivo y limpiar.

**Tiempo:** 20 min · **Conceptos:** `search`, tags vs digests, `image inspect`, `history`, `tag`, `save`/`load`, `commit`, `rmi`, `image prune`, `system df`

![Capas de una imagen](../../docs/assets/diagrams/layers.svg)

## Antes de empezar

```console
$ bash exercises/03-imagenes/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Busca imágenes en un registry

```console
$ podman search --limit 5 docker.io/nginx
NAME                                   DESCRIPTION
docker.io/library/nginx                Official build of Nginx.
docker.io/nginx/nginx-ingress          NGINX and  NGINX Plus Ingress Controllers fo...
...
$ podman search --list-tags --limit 10 docker.io/library/alpine
NAME                      TAG
docker.io/library/alpine  2.6
docker.io/library/alpine  2.7
...
```

> 💡 **Tip:** prefiere imágenes **oficiales** (`docker.io/library/...`) o de editores verificados. También hay otros registries: `quay.io`, `ghcr.io`, `registry.fedoraproject.org`, `public.ecr.aws`.

### Paso 2 — Tags vs digests

Un **tag** (`3.22`, `latest`) es una etiqueta *móvil*: hoy apunta a una imagen, mañana a otra. Un **digest** (`sha256:...`) identifica el contenido exacto y **nunca cambia**.

```console
$ podman image inspect --format '{{.Digest}}' docker.io/library/alpine:3.22
sha256:9db2934886712d877c932e07249c75a59e6ca27adfbccc05261987a17bef2d63
$ podman images --digests docker.io/library/alpine
```

```anatomia
podman image inspect --format '{{.Digest}}' docker.io/library/alpine:3.22
podman image inspect → todos los metadatos de una imagen, en JSON
--format → en lugar del JSON entero, solo lo que pide la plantilla
'{{.Digest}}' → plantilla de Go: `{{.Campo}}` saca un campo del JSON. Comillas simples para que la shell no toque las llaves
docker.io/library/alpine:3.22 → la imagen, por su nombre con *tag*
```

Puedes descargar por digest: `podman pull docker.io/library/alpine@sha256:...` — así te aseguras de que siempre es la misma imagen.

### Paso 3 — Mira las capas

```console
$ podman history docker.io/library/nginx:1.29-alpine
ID            CREATED       CREATED BY                                     SIZE
812d47f806db  7 months ago  RUN /bin/sh -c set -x     && apkArch="$(ca...  50.1MB
<missing>     7 months ago  ENV ACME_VERSION=0.3.1                         0B
<missing>     7 months ago  ENV NJS_RELEASE=1                              0B
...
<missing>     7 months ago  ADD alpine-minirootfs-3.23... /                8.73MB
$ podman image tree docker.io/library/nginx:1.29-alpine
```

Cada instrucción del Containerfile que crea archivos (`RUN`, `COPY`, `ADD`) es una **capa** con tamaño; las demás (`ENV`, `CMD`, `EXPOSE`) solo cambian metadatos (0 B). `<missing>` solo significa que esa capa intermedia no tiene una imagen propia en tu máquina. Las capas se **comparten**: nginx:alpine reutiliza la capa base de Alpine que ya tienes.

### Paso 4 — Inspecciona metadatos útiles

```console
$ podman image inspect --format '{{.Config.Cmd}} | {{.Config.Entrypoint}} | {{.Config.ExposedPorts}}' docker.io/library/nginx:1.29-alpine
[nginx -g daemon off;] | [/docker-entrypoint.sh] | map[80/tcp:{}]
$ podman image inspect --format '{{.Architecture}} {{.Os}}' docker.io/library/nginx:1.29-alpine
amd64 linux
```

### Paso 5 — Etiqueta (tag) una imagen

```console
$ podman tag docker.io/library/alpine:3.22 localhost/lab-alpine:base
$ podman images localhost/lab-alpine
REPOSITORY            TAG   IMAGE ID      CREATED      SIZE
localhost/lab-alpine  base  812e99317af7  3 weeks ago  8.6 MB
```

¡Mismo **IMAGE ID**! `tag` no copia nada, solo añade otro nombre a la misma imagen. `localhost/` indica "imagen local, no viene de ningún registry".

### Paso 6 — Crea una imagen desde un contenedor (`commit`)

```console
$ podman run --name lab-tmp docker.io/library/alpine:3.22 apk add --no-cache curl
$ podman commit lab-tmp localhost/lab-alpine:curl
$ podman rm lab-tmp
$ podman run --rm localhost/lab-alpine:curl curl --version | head -1
curl 8.14.1 (x86_64-alpine-linux-musl) ...
```

> ⚠️ **Cuidado:** `commit` es útil para experimentar, pero no es reproducible (nadie sabe cómo se hizo la imagen). Lo correcto es un **Containerfile** (ejercicio 06).

### Paso 7 — Exporta e importa (sin registry)

```console
$ podman save -o /tmp/lab-alpine-curl.tar localhost/lab-alpine:curl
$ ls -lh /tmp/lab-alpine-curl.tar
-rw-r--r-- 1 tu tu 14M ... /tmp/lab-alpine-curl.tar
$ podman rmi localhost/lab-alpine:curl
$ podman load -i /tmp/lab-alpine-curl.tar
Loaded image: localhost/lab-alpine:curl
```

Útil para mover imágenes a máquinas sin internet. Puedes abrir el `.tar` para ver las capas: `tar tf /tmp/lab-alpine-curl.tar`.

> 🐚 **Shell · `/tmp`, `ls -lh` y `tar tf`:** `/tmp` es la carpeta de temporales y **se vacía al reiniciar**: si dejas el ejercicio para otro día, el `.tar` ya no estará y el `check.sh` fallará (repite el `save`). `ls -lh` muestra el tamaño en unidades legibles (`14M`); `tar tf` lista el contenido de un `.tar` sin extraerlo.

### Paso 8 — ¿Cuánto espacio uso?

```console
$ podman system df
TYPE           TOTAL  ACTIVE  SIZE    RECLAIMABLE
Images         9      0       547.4MB 547.4MB (100%)
Containers     0      0       0B      0B (0%)
Local Volumes  0      0       0B      0B (0%)
```

### Paso 9 — Borra imágenes

```console
$ podman rmi localhost/lab-alpine:base
Untagged: localhost/lab-alpine:base
$ podman image prune
WARNING! This command removes all dangling images.
Are you sure you want to continue? [y/N] y
```

Con `rmi` sobre un tag que comparte ID con otro, solo se quita el nombre (*Untagged*). `image prune` pregunta antes de borrar (responde `y`, o usa `-f` para que no pregunte) y borra las imágenes "colgantes" (`<none>`); `image prune -a` borra **todas** las que no usa ningún contenedor (¡cuidado!).

## Verifica

Deja `localhost/lab-alpine:curl` cargada (paso 7) y el archivo `/tmp/lab-alpine-curl.tar`:

```console
$ bash exercises/03-imagenes/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐⭐ Lista solo los nombres `repositorio:tag` de tus imágenes, sin tabla.
2. ⭐⭐ ¿Cuántas capas tiene `docker.io/library/python:3.13-alpine`?
3. ⭐⭐⭐ Descarga `docker.io/library/alpine:3.21` para otra arquitectura (`arm64`) y comprueba su arquitectura con `inspect`. ⚠️ Usa **3.21**, no 3.22: una imagen descargada para otra arquitectura **reemplaza** a la local con el mismo nombre, y el resto del taller necesita `alpine:3.22` para tu arquitectura.
4. ⭐⭐ Encuentra cuál de tus imágenes ocupa más espacio, ordenando la salida.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `podman images` acepta `--format`. Para ver sus campos: `podman images --format '{{json .}}'`, y [cheat sheet: plantillas `--format`](../../docs/md/cheatsheet.md#plantillas---format).
- **2.** Las capas están en `podman image inspect`, dentro de `.RootFS.Layers`, que es una **lista**. ¿Cómo se cuenta una lista en una plantilla?
- **3.** `podman pull --help | grep -i arch`. Para comprobarlo, el paso 4 te mostró el campo `.Architecture`.
- **4.** `podman images --help | grep -i sort`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `--format '{{.Repository}}:{{.Tag}}'`.
- **2.** `podman image inspect --format '{{len .RootFS.Layers}}' IMAGEN`.
- **3.** `podman pull --arch arm64 …:3.21` y `podman image inspect --format '{{.Architecture}}' …:3.21`. Bórrala al terminar.
- **4.** `--sort size` ordena de menor a mayor: la más grande es la última línea (`| tail -1`).

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ podman rmi localhost/lab-alpine:curl
$ rm /tmp/lab-alpine-curl.tar
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `podman search [--list-tags] TERM` | Buscar en registries |
| `podman image inspect --format ...` | Metadatos de una imagen |
| `podman history IMG` / `image tree IMG` | Ver capas |
| `podman tag SRC DST` | Otro nombre para la misma imagen |
| `podman commit CONT IMG` | Contenedor → imagen (solo para experimentar) |
| `podman save -o f.tar IMG` / `load -i f.tar` | Exportar / importar |
| `podman rmi IMG` / `image prune [-a]` | Borrar |
| `podman system df` | Espacio usado |
