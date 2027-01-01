# 05 · Volúmenes y persistencia de datos

> **Objetivo:** que tus datos sobrevivan cuando borras un contenedor. Comparar *named volumes* con *bind mounts* y entender cómo se ven los permisos en modo rootless.

**Tiempo:** 25 min · **Conceptos:** `volume create/ls/inspect/rm`, `-v nombre:/ruta`, `-v ./dir:/ruta`, `--mount`, `:Z`, user namespaces, `podman unshare`, `--userns=keep-id`, `-e`

![Bind mount vs volumen](../../docs/assets/diagrams/volumes.svg)

## Antes de empezar

```console
$ bash exercises/05-volumenes/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — El problema: la capa escribible muere con el contenedor

```console
$ podman run --name lab-efimero docker.io/library/alpine:3.22 sh -c 'echo importante > /dato.txt'
$ podman rm lab-efimero
$ podman run --rm docker.io/library/alpine:3.22 cat /dato.txt
cat: can't open '/dato.txt': No such file or directory
```

Al borrar el contenedor, se fue todo lo que escribió.

### Paso 2 — Crea un named volume

```console
$ podman volume create lab-datos
lab-datos
$ podman volume ls
DRIVER      VOLUME NAME
local       lab-datos
$ podman volume inspect --format '{{.Mountpoint}}' lab-datos
/home/tu/.local/share/containers/storage/volumes/lab-datos/_data
```

Podman gestiona la carpeta por ti. Es la forma recomendada para datos de bases de datos.

### Paso 3 — Escribe y lee desde contenedores distintos

```console
$ podman run --rm -v lab-datos:/data docker.io/library/alpine:3.22 sh -c 'echo "hola $(date +%T)" >> /data/log.txt'
$ podman run --rm -v lab-datos:/data docker.io/library/alpine:3.22 sh -c 'echo "otra vez $(date +%T)" >> /data/log.txt'
$ podman run --rm -v lab-datos:/data:ro docker.io/library/alpine:3.22 cat /data/log.txt
hola 18:51:10
otra vez 18:51:12
```

> 🐚 **Shell · comillas dentro de comillas y `>>`:** las comillas **simples** de fuera protegen todo de tu shell, así que `>>`, `$(date)` y las comillas dobles de dentro los interpreta la shell **del contenedor**: el archivo se escribe en `/data` (el volumen), no en tu máquina. `>>` añade una línea al final sin borrar lo anterior. Ver [00b, pasos 7 y 9](../00b-shell/README.md).

Tres contenedores distintos (y ya borrados) compartieron los mismos datos.

> 💡 **Tip:** si usas `-v nombre:/ruta` con un volumen que no existe, Podman lo crea automáticamente.

### Paso 4 — Una base de datos real con persistencia

```console
$ podman run -d --name lab-pg \
    -e POSTGRES_PASSWORD=lab -e POSTGRES_DB=tienda \
    -v lab-pgdata:/var/lib/postgresql/data \
    --health-cmd 'pg_isready -h 127.0.0.1 -U postgres' --health-interval 2s \
    docker.io/library/postgres:17-alpine
$ podman wait --condition healthy lab-pg
-1
$ podman exec lab-pg psql -U postgres -d tienda -c \
    "CREATE TABLE frutas(nombre text); INSERT INTO frutas VALUES ('mango'),('guayaba');"
CREATE TABLE
INSERT 0 2
```

```anatomia
podman run -d --name lab-pg -e POSTGRES_PASSWORD=lab -e POSTGRES_DB=tienda -v lab-pgdata:/var/lib/postgresql/data --health-cmd 'pg_isready -h 127.0.0.1 -U postgres' --health-interval 2s docker.io/library/postgres:17-alpine
-e POSTGRES_PASSWORD=lab           → variable de entorno: la imagen la lee para crear el usuario la primera vez
-e POSTGRES_DB=tienda              → otra variable: crea además la base de datos `tienda`
lab-pgdata                         → origen del `-v`: sin `./` ni `/`, es el **nombre** de un volumen de Podman
/var/lib/postgresql/data           → destino: donde Postgres guarda sus datos dentro del contenedor
--health-cmd 'pg_isready -h 127.0.0.1 -U postgres' → healthcheck: el comando que dice si Postgres ya acepta conexiones
--health-interval 2s               → cada cuánto se ejecuta ese comando
docker.io/library/postgres:17-alpine → la imagen
```

- `-e VAR=valor` pasa variables de entorno; la imagen de postgres las usa para inicializarse la primera vez.
- Postgres tarda unos segundos en estar listo. En vez de adivinar con un `sleep`, le damos un **healthcheck**: `--health-cmd` es un comando que Podman ejecuta dentro del contenedor cada `--health-interval`; si sale con código 0, el contenedor está *healthy*. `pg_isready` es justo eso para Postgres.
- `podman wait --condition healthy` **bloquea** hasta que el contenedor esté sano (el `-1` que imprime no es un error: es el código de salida "todavía no ha terminado"). Mira el estado con `podman ps`: `Up 4 seconds (healthy)`.

> 💡 **Tip:** ¿por qué `-h 127.0.0.1`? Al inicializarse, la imagen arranca un Postgres *temporal* que solo acepta conexiones locales por socket, crea la base de datos y se reinicia. Preguntando por TCP solo respondemos "listo" al servidor definitivo.

### Paso 5 — Destruye el contenedor… y recupera los datos

```console
$ podman rm -f lab-pg
$ podman run -d --name lab-pg \
    -e POSTGRES_PASSWORD=lab \
    -v lab-pgdata:/var/lib/postgresql/data \
    --health-cmd 'pg_isready -h 127.0.0.1 -U postgres' --health-interval 2s \
    docker.io/library/postgres:17-alpine
$ podman wait --condition healthy lab-pg
$ podman exec lab-pg psql -U postgres -d tienda -c "SELECT * FROM frutas;"
 nombre
---------
 mango
 guayaba
(2 rows)
```

Contenedor nuevo, mismos datos. **Así se actualiza una base de datos**: borras el contenedor viejo y creas uno con la imagen nueva apuntando al mismo volumen.

### Paso 6 — Bind mount: una carpeta tuya

Antes, apunta **tus** números: los ejemplos usan `1000` y `100000`, pero en tu máquina pueden ser otros.

```console
$ id -u
1000
$ grep "^$USER:" /etc/subuid
tu:100000:65536
```

El primero es tu UID; la segunda línea dice que tus *subuids* empiezan en `100000` y son `65536`. Sustituye tus valores donde veas 1000 y 100000.

```console
$ mkdir -p /tmp/lab-bind
$ podman run --rm -v /tmp/lab-bind:/data:Z docker.io/library/alpine:3.22 sh -c 'echo desde-root > /data/a.txt'
$ ls -ln /tmp/lab-bind
-rw-r--r-- 1 1000 1000 11 ... a.txt
```

> 🐚 **Shell · cómo leer `ls -ln`:** en `-rw-r--r-- 1 1000 1000 11 … a.txt`, el primer bloque son los permisos: `-` = archivo (`d` = carpeta) y luego tres grupos `rwx` (leer, escribir, ejecutar) para el **dueño**, el **grupo** y **los demás**. Después vienen el nº de enlaces, el **UID del dueño**, el **GID del grupo**, el tamaño y el nombre. Aquí solo el dueño (UID 1000) puede escribir.

El contenedor escribió como `root` (UID 0), pero en tu máquina el archivo es **tuyo** (UID 1000, o el que te dio `id -u`). `ls -n` muestra números (UID/GID) en vez de nombres, que es justo lo que queremos comparar. En rootless, el root del contenedor **es tu usuario**.

### Paso 7 — El "misterio" de los permisos (user namespaces)

Ahora intenta escribir como un usuario **no root** del contenedor:

```console
$ podman run --rm --user 1000:1000 -v /tmp/lab-bind:/data:Z docker.io/library/alpine:3.22 touch /data/b.txt
touch: /data/b.txt: Permission denied
```

¿Por qué? Podman mapea los UIDs así (míralo con `podman unshare cat /proc/self/uid_map`):

| Dentro del contenedor | En tu máquina |
|---|---|
| 0 (root) | 1000 (tú) |
| 1 | 100000 (tu primer *subuid*) |
| 2 | 100001 |
| N | 100000 + N − 1 |
| 65536 | 165535 (el último) |

Así que el UID 1000 del contenedor es el **100999** de tu máquina (100000 + 1000 − 1): un usuario que no existe y que no tiene permiso en tu carpeta. El "− 1" es porque el UID 0 ya está ocupado por ti, y la cuenta de *subuids* empieza en el UID 1. Puedes "ver como el contenedor" con `podman unshare`:

```console
$ podman unshare ls -ln /tmp/lab-bind
-rw-r--r-- 1 0 0 11 ... a.txt
```

![User namespaces](../../docs/assets/diagrams/userns.svg)

### Paso 8 — Dos soluciones

**A) `--userns=keep-id`:** tu UID se mapea a sí mismo dentro del contenedor. Ideal para herramientas de desarrollo:

```console
$ podman run --rm --userns=keep-id -v /tmp/lab-bind:/data:Z docker.io/library/alpine:3.22 sh -c 'id -u; touch /data/b.txt'
1000
$ ls -ln /tmp/lab-bind
-rw-r--r-- 1 1000 1000 11 ... a.txt
-rw-r--r-- 1 1000 1000  0 ... b.txt
```

**B) `podman unshare chown`:** cambia el dueño *visto desde el contenedor*:

```console
$ podman unshare chown 1000:1000 /tmp/lab-bind
$ ls -lnd /tmp/lab-bind
drwxr-xr-x 2 100999 100999 ... /tmp/lab-bind
```

> ⚠️ **Cuidado:** tras la opción B ya no podrás borrar esa carpeta normalmente (es de un subuid). Bórrala con `podman unshare rm -rf /tmp/lab-bind`.

### Paso 9 — `-v` vs `--mount`

Son equivalentes; `--mount` es más explícito y legible en scripts:

```console
$ podman run --rm --mount type=volume,source=lab-datos,target=/data,readonly \
    docker.io/library/alpine:3.22 ls /data
log.txt
```

### ¿Cuándo usar cada uno?

| | Named volume | Bind mount |
|---|---|---|
| Quién elige la ruta | Podman | Tú |
| Ideal para | Bases de datos, datos de apps | Código en desarrollo, configs |
| Permisos | Podman los ajusta solo | Cuidado con UIDs |
| Backup | `podman volume export` | Copiar la carpeta |

## Verifica

Deja `lab-pg` corriendo con el volumen `lab-pgdata` y la tabla `frutas`, y el volumen `lab-datos` con `log.txt`:

```console
$ bash exercises/05-volumenes/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐⭐ Haz un backup del volumen `lab-datos` a un `.tar` y restáuralo en un volumen nuevo `lab-datos-copia`.
2. ⭐⭐ Lista los volúmenes que no usa ningún contenedor.
3. ⭐ Monta un **archivo** (no una carpeta) de configuración, de solo lectura, dentro de un contenedor.
4. ⭐⭐ Usa un `tmpfs` (en RAM) para `/tmp` del contenedor y comprueba con `df -h /tmp` dentro.
5. ⭐⭐⭐ ¿Qué pasa si montas un volumen **vacío** sobre una carpeta del contenedor que ya tenía archivos? Pruébalo con `-v lab-nuevo:/etc/nginx` en nginx y mira dentro del volumen. ¿Pasaría lo mismo con un bind mount de una carpeta vacía?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `podman volume --help`: hay subcomandos para sacar el contenido de un volumen y para meterlo.
- **2.** `podman volume ls --help` y busca los filtros. Un volumen sin dueño se llama *dangling*.
- **3.** `-v` funciona con archivos igual que con carpetas. Crea uno en `/tmp` con `echo … >`.
- **4.** `podman run --help | grep -i tmpfs`.
- **5.** Para ver qué hay en el volumen, móntalo en un Alpine efímero y haz `ls`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `podman volume export lab-datos -o /tmp/lab-datos.tar`, luego `podman volume create lab-datos-copia` y `podman volume import lab-datos-copia /tmp/lab-datos.tar`.
- **2.** `--filter dangling=true`.
- **3.** `-v /tmp/lab-app.conf:/etc/app.conf:ro,Z`.
- **4.** `--tmpfs /tmp:size=64m`.
- **5.** `podman run --rm -v lab-nuevo:/x docker.io/library/alpine:3.22 ls /x`. Con un bind mount, en cambio, tu carpeta **tapa** la del contenedor.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ podman rm -f lab-pg
$ podman volume rm lab-datos lab-pgdata
$ podman unshare rm -rf /tmp/lab-bind
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `podman volume create/ls/inspect/rm` | Gestionar volúmenes |
| `-v vol:/ruta[:ro]` | Montar un named volume |
| `-v ./dir:/ruta[:ro,Z]` | Montar una carpeta del host |
| `--mount type=...,source=...,target=...` | Sintaxis explícita |
| `-e VAR=valor` | Variable de entorno |
| `podman unshare CMD` | Ejecutar como "root del contenedor" |
| `--userns=keep-id` | Tu UID también dentro |
| `podman volume export/import` | Backup y restauración |
