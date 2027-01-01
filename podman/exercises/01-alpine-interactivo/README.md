# 01 · Alpine interactivo

> **Objetivo:** descargar tu primera imagen, entrar a un contenedor con una shell, instalar paquetes dentro y entender qué pasa con el contenedor cuando sales.

**Tiempo:** 15 min · **Conceptos:** `pull`, `images`, `run -it`, `--rm`, `ps -a`, `start -ai`, `attach`, `rm`

![Flujo pull → run](../../docs/assets/diagrams/pull-run.svg)

## Requisitos

- Haber leído [00 · Conceptos](../../docs/md/00-conceptos.md) (5 min).
- Saber lo básico de la terminal: tuberías, `$?`, comillas. Si dudas, haz [00b · Shell mínima](../00b-shell/README.md) (20 min).
- `bash scripts/doctor.sh` sin errores.

## Antes de empezar

```console
$ bash exercises/01-alpine-interactivo/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Descarga la imagen de Alpine

Alpine Linux es una distro mínima (~8 MB), perfecta para experimentar.

```console
$ podman pull docker.io/library/alpine:3.22
Trying to pull docker.io/library/alpine:3.22...
Getting image source signatures
Copying blob ...
Writing manifest to image destination
812e99317af7...
```

El nombre completo tiene 4 partes: **registry** (`docker.io`) / **namespace** (`library`) / **repositorio** (`alpine`) : **tag** (`3.22`).

> 🐳 **En Docker era…** `docker pull alpine`. Podman también acepta nombres cortos, pero depende de tu `/etc/containers/registries.conf`. Usar el nombre completo **siempre** funciona y evita que te pregunte de qué registry descargar.

### Paso 2 — Mira tus imágenes locales

```console
$ podman images
REPOSITORY                TAG    IMAGE ID      CREATED      SIZE
docker.io/library/alpine  3.22   812e99317af7  3 weeks ago  8.6 MB
```

Las imágenes rootless se guardan en `~/.local/share/containers/storage` — en **tu** home, no en `/var/lib`.

### Paso 3 — Ejecuta un comando y sal

```console
$ podman run --rm docker.io/library/alpine:3.22 cat /etc/os-release
NAME="Alpine Linux"
ID=alpine
VERSION_ID=3.22.8
...
```

`run` = crear + arrancar. El contenedor vive solo mientras dura `cat`; `--rm` lo borra al terminar.

### Paso 4 — Abre una sesión interactiva

```console
$ podman run -it --name lab-alpine docker.io/library/alpine:3.22 sh
/ #
```

```anatomia
podman run -it --name lab-alpine docker.io/library/alpine:3.22 sh
podman run → crea un contenedor nuevo y lo arranca
-it → dos opciones juntas: `-i` (*interactive*) mantiene abierta la entrada estándar y `-t` (*tty*) te da una terminal de verdad (prompt, colores, Ctrl-C)
--name lab-alpine → un nombre fácil de recordar (si no, Podman inventa uno como `vigilant_turing`)
docker.io/library/alpine:3.22 → la imagen: *registry* / usuario / nombre : *tag*
sh → el comando que corre dentro. Alpine trae `sh` (BusyBox), **no** `bash`
```

### Paso 5 — Explora dentro del contenedor

Ahora estás *dentro*. Prueba:

```console
/ # cat /etc/alpine-release
3.22.8
/ # whoami
root
/ # ps aux
PID   USER     TIME  COMMAND
    1 root      0:00 sh
    7 root      0:00 ps aux
/ # hostname
a1b2c3d4e5f6
```

Fíjate: tu shell es el **PID 1**. El contenedor solo ve sus propios procesos.

> 💡 **Tip:** Eres `root` *dentro* del contenedor, pero en tu máquina ese proceso corre como **tu usuario**. Eso es *rootless*. Compruébalo en otra terminal con `ps -o user,pid,cmd -C sh`.

> 🐚 **Shell · otra terminal y `ps`:** abre una pestaña nueva de la terminal (Ctrl-Shift-T); el contenedor sigue vivo en la primera. `ps` lista procesos: `-C sh` filtra los que se llaman `sh` y `-o user,pid,cmd` elige las columnas (usuario, PID y comando). Verás tu usuario, no `root`.

### Paso 6 — Instala un paquete

> 🐚 **Shell · `|` y `>`:** `curl -sI URL | head -1` pide solo las cabeceras de la página (`-I`; `-s` quita la barra de progreso) y la tubería deja solo la primera línea. `echo "…" > archivo` escribe el texto en un archivo (lo crea o lo reemplaza). Aquí todo ocurre **dentro** del contenedor: estás en su shell (`/ #`). Más en [00b, pasos 3 y 7](../00b-shell/README.md).

```console
/ # apk add --no-cache curl
fetch https://dl-cdn.alpinelinux.org/alpine/v3.22/main/x86_64/APKINDEX.tar.gz
...
OK: 12 MiB in 21 packages
/ # curl -sI https://podman.io | head -1
HTTP/2 200
/ # echo "hola desde el contenedor" > /root/nota.txt
```

Lo que instalas vive en la **capa escribible** de *este* contenedor, no en la imagen.

### Paso 7 — Sal sin detener el contenedor (detach)

Presiona **Ctrl-P** y luego **Ctrl-Q**. Vuelves a tu terminal y el contenedor sigue vivo:

```console
$ podman ps
CONTAINER ID  IMAGE                          COMMAND  CREATED        STATUS        NAMES
a1b2c3d4e5f6  docker.io/library/alpine:3.22  sh       2 minutes ago  Up 2 minutes  lab-alpine
```

Vuelve a entrar con `attach` (pulsa Enter para ver el prompt):

```console
$ podman attach lab-alpine
/ #
```

### Paso 8 — Sal con `exit` y observa el estado

```console
/ # exit
$ podman ps
CONTAINER ID  IMAGE  COMMAND  CREATED  STATUS  PORTS  NAMES
$ podman ps -a
CONTAINER ID  IMAGE                          COMMAND  CREATED        STATUS                    NAMES
a1b2c3d4e5f6  docker.io/library/alpine:3.22  sh       5 minutes ago  Exited (0) 3 seconds ago  lab-alpine
```

Al terminar el PID 1 (`sh`), el contenedor se **detiene**, pero **no se borra** (no usamos `--rm`). `ps` solo muestra los que corren; `ps -a` muestra todos.

### Paso 9 — Reanuda el mismo contenedor

```console
$ podman start -ai lab-alpine
/ # cat /root/nota.txt
hola desde el contenedor
/ # which curl
/usr/bin/curl
/ # exit
```

¡Tu archivo y `curl` siguen ahí! Es el **mismo** contenedor. `-a` = attach, `-i` = interactivo.

### Paso 10 — Comprueba que la imagen no cambió

```console
$ podman run --rm docker.io/library/alpine:3.22 which curl
$ echo $?
1
```

> 🐚 **Shell · `$?`:** guarda el código de salida del último comando: `0` = éxito, cualquier otro número = fallo. `which curl` no imprime nada y sale con `1` porque no encontró `curl`. Ver [00b, paso 4](../00b-shell/README.md).

Un contenedor nuevo desde la misma imagen **no** tiene `curl`. Los cambios eran solo de `lab-alpine`.

![Imagen vs contenedor](../../docs/assets/diagrams/layers.svg)

## Verifica

Deja el contenedor `lab-alpine` creado (detenido está bien) y corre:

```console
$ bash exercises/01-alpine-interactivo/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Corre un contenedor de Alpine que imprima la fecha y se borre solo, en **una** línea.
2. ⭐⭐⭐ Abre una sesión interactiva con **`bash`** en lugar de `sh`. Alpine no trae bash: instálalo y lánzalo en el **mismo** `podman run`, sin entrar antes con `sh`.
3. ⭐ Ejecuta un comando dentro de `lab-alpine` **mientras corre**, desde otra terminal, sin hacer attach.
4. ⭐ Usa `podman diff lab-alpine` para ver qué archivos cambiaron respecto a la imagen. ¿Qué significan las letras de la izquierda?
5. ⭐⭐ Prueba otra distro: `docker.io/library/debian:stable-slim` o `registry.fedoraproject.org/fedora-minimal`. ¿Qué gestor de paquetes tiene cada una?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** El paso 3 ya hacía algo muy parecido. ¿Qué comando de Linux imprime la fecha?
- **2.** Necesitas que el contenedor haga **dos** cosas seguidas (instalar y lanzar), y un contenedor ejecuta **un** programa. Repasa `&&` y `sh -c` en [00b, pasos 4 y 8](../00b-shell/README.md).
- **3.** El subcomando se llama como "ejecutar" en inglés. Se ve a fondo en el 02, paso 3.
- **4.** Las letras son iniciales de palabras en inglés.
- **5.** Entra en cada una y mira qué programas de paquetes existen: `apt`, `dnf`, `microdnf`, `apk`…

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `podman run --rm IMAGEN date`.
- **2.** `podman run -it --rm IMAGEN sh -c "apk add --no-cache bash && exec bash"`. Pregúntate para qué está el `exec`.
- **3.** `podman exec lab-alpine COMANDO` (si estaba detenido, antes `podman start lab-alpine`).
- **4.** `A` = *added*, `C` = *changed*, `D` = *deleted*.
- **5.** Dentro de cada una: `ls /usr/bin | grep -E 'apt|dnf|apk'`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ podman rm lab-alpine
lab-alpine
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `podman pull IMG` | Descarga una imagen |
| `podman images` | Lista imágenes locales |
| `podman run -it --name N IMG sh` | Crea y entra a un contenedor interactivo |
| `podman run --rm IMG cmd` | Corre un comando y borra el contenedor |
| Ctrl-P Ctrl-Q | Sale sin detener (detach) |
| `podman attach N` | Vuelve a conectarte |
| `podman ps` / `ps -a` | Contenedores corriendo / todos |
| `podman start -ai N` | Arranca uno detenido y entra |
| `podman rm N` | Borra un contenedor |
