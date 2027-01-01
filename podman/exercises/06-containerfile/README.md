# 06 · Containerfile: construye tu propia imagen

> **Objetivo:** empaquetar una app Python (Flask) en una imagen propia, entender la caché de capas y aplicar buenas prácticas: multi-stage, usuario no root, `.containerignore`.

**Tiempo:** 30 min · **Conceptos:** `Containerfile`, `FROM`/`RUN`/`COPY`/`ENV`/`WORKDIR`/`USER`/`EXPOSE`/`CMD`, `podman build`, caché, multi-stage, `--build-arg`

La app de esta carpeta (`app/`) se reutiliza en los ejercicios 07 a 12, así que **termina este antes de seguir**.

> 📁 **Este ejercicio se hace dentro de su carpeta.** Todos los comandos, desde el paso 2 hasta la limpieza, asumen que estás en `exercises/06-containerfile/`. Al terminar, la limpieza te devuelve a `podman/` con `cd ../..` (`..` es la carpeta de arriba: sube dos niveles). Si te pierdes: `pwd` te dice dónde estás.

![Del Containerfile a la imagen](../../docs/assets/diagrams/build.svg)

## La app

```text
app/
├── app.py               # Flask: muestra el hostname y cuenta visitas en Redis
├── requirements.txt     # flask, redis, gunicorn
├── Containerfile.naive  # ❌ versión ingenua
├── Containerfile        # ✅ versión buena
└── .containerignore     # qué no enviar al build
```

> 🐳 **En Docker era…** `Dockerfile`. Podman (vía **Buildah**) acepta los dos nombres y la sintaxis es idéntica. `Containerfile` es el nombre neutral.

## Antes de empezar

```console
$ bash exercises/06-containerfile/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Lee el Containerfile ingenuo

```dockerfile
FROM docker.io/library/python:3.13-alpine
WORKDIR /app
COPY . .
RUN pip install -r requirements.txt
CMD ["gunicorn", "-b", "0.0.0.0:5000", "app:app"]
```

| Instrucción | Qué hace |
|---|---|
| `FROM` | Imagen base de la que partimos |
| `WORKDIR` | Carpeta de trabajo (la crea si no existe) |
| `COPY . .` | Copia el **contexto de build** a la imagen |
| `RUN` | Ejecuta un comando *durante el build* y guarda el resultado como capa |
| `CMD` | Comando por defecto *al correr* el contenedor |

### Paso 2 — Constrúyelo

```console
$ cd exercises/06-containerfile
$ podman build -t localhost/lab-app:naive -f app/Containerfile.naive app
STEP 1/5: FROM docker.io/library/python:3.13-alpine
STEP 2/5: WORKDIR /app
STEP 3/5: COPY . .
STEP 4/5: RUN pip install -r requirements.txt
Collecting flask==3.1.* ...
STEP 5/5: CMD ["gunicorn", "-b", "0.0.0.0:5000", "app:app"]
COMMIT localhost/lab-app:naive
Successfully tagged localhost/lab-app:naive
```

```anatomia
podman build -t localhost/lab-app:naive -f app/Containerfile.naive app
podman build → construye una imagen siguiendo un Containerfile, paso a paso (`STEP 1/5`…)
-t localhost/lab-app:naive → el nombre y el *tag* de la imagen resultante; `localhost/` indica que es tuya, no de un registry
-f app/Containerfile.naive → qué Containerfile usar (por defecto busca `Containerfile` o `Dockerfile` en el contexto)
app → el **contexto**: la carpeta cuyos archivos puede ver `COPY`. Lo que no esté ahí, no existe para el build
```

### Paso 3 — Pruébalo y descubre sus problemas

```console
$ podman run --rm -d --name lab-naive -p 5000:5000 localhost/lab-app:naive
$ curl -s 127.0.0.1:5000/health
{"host":"3c1d...","redis":null,"status":"ok"}
$ podman exec lab-naive id
uid=0(root) gid=0(root) ...
$ podman stop lab-naive
```

Problemas:

1. **Corre como root** dentro del contenedor.
2. **Caché ineficiente:** `COPY . .` va *antes* de `pip install`. Si cambias una línea de `app.py`, se invalida la caché y se reinstalan **todas** las dependencias.
3. Mezcla herramientas de build con la imagen final.

### Paso 4 — Lee el Containerfile bueno

Ábrelo: [`app/Containerfile`](app/Containerfile). Las ideas clave:

- **Multi-stage:** una etapa `build` instala dependencias en un *virtualenv* `/venv`; la etapa final solo copia `/venv` con `COPY --from=build`. Todo lo demás de la etapa `build` se descarta.
- **Orden para la caché:** primero `COPY requirements.txt` + `pip install`, **después** `COPY app.py`. Lo que cambia más seguido va al final.
- **`USER app`:** la app corre como UID 1001, no como root.
- **`LABEL`:** metadatos (quién, qué, versión).
- **`--bind [::]:5000`:** escucha en IPv4 **e** IPv6 (ver *troubleshooting* si `curl localhost` te da "connection reset").

### Paso 5 — Construye la versión buena

```console
$ podman build -t localhost/lab-app:1.0 app
[1/2] STEP 1/5: FROM docker.io/library/python:3.13-alpine AS build
...
[2/2] COMMIT localhost/lab-app:1.0
Successfully tagged localhost/lab-app:1.0
$ podman images localhost/lab-app
REPOSITORY         TAG    IMAGE ID      CREATED         SIZE
localhost/lab-app  1.0    70f5ec730f8b  5 seconds ago   69.1 MB
localhost/lab-app  naive  d3f1c8abb699  2 minutes ago   68 MB
```

> 💡 **Tip:** aquí el tamaño casi no cambia porque estas dependencias no necesitan compilarse. Multi-stage brilla cuando la etapa de build necesita `gcc`, `make`, Node, Go… y la imagen final no. ¡En Go puedes pasar de 800 MB a 10 MB!

### Paso 6 — Comprueba la caché

Cambia algo en `app.py` (por ejemplo el título `🦭 lab-app` → `🦭 lab-app v1.1`) y reconstruye:

> 🐚 **Shell · editar un archivo:** usa tu editor de siempre o, en la terminal, `nano app/app.py` (Ctrl-O guarda, Ctrl-X sale). La ruta es relativa a donde estás: `exercises/06-containerfile/`. Ver [00b, paso 10](../00b-shell/README.md).

```console
$ podman build -t localhost/lab-app:1.1 app
[1/2] STEP 4/5: COPY requirements.txt .
--> Using cache 783d4afd5ed7...
[1/2] STEP 5/5: RUN pip install --no-cache-dir -r requirements.txt
--> Using cache 80e0d24d5273...
...
[2/2] STEP 7/10: COPY --chown=app app.py .
```

`pip install` sale de la caché ("Using cache"): solo se rehacen las capas desde `COPY app.py`. Rebuild en ~1 s en lugar de ~10 s.

### Paso 7 — Corre tu imagen

```console
$ podman run -d --name lab-app -p 5000:5000 localhost/lab-app:1.0
$ curl -s localhost:5000/health
{"host":"c6355fca2d1e","redis":null,"status":"ok"}
$ podman exec lab-app id
uid=1001(app) gid=1001(app) groups=1001(app)
$ podman logs lab-app
[INFO] Starting gunicorn 23.0.0
[INFO] Listening at: http://[::]:5000 (1)
```

Abre <http://localhost:5000>. Verás "Visitas: sin Redis" — lo arreglamos en el ejercicio 07.

### Paso 8 — Sobrescribe la configuración al correr

```console
$ podman rm -f lab-app
$ podman run -d --name lab-app -p 5000:5000 -e APP_COLOR=darkgreen localhost/lab-app:1.0
$ podman run --rm localhost/lab-app:1.0 pip show flask
Name: Flask
Version: 3.1.3
...
```

- `-e` cambia variables de entorno (la app lee `APP_COLOR`).
- Lo que escribes tras la imagen **reemplaza el `CMD`**.

### Paso 9 — Inspecciona tu imagen

```console
$ podman image inspect --format '{{.Config.User}} {{.Config.ExposedPorts}} {{.Config.Labels}}' localhost/lab-app:1.0
app map[5000/tcp:{}] map[lab:podman-lab org.opencontainers.image.description:App de ejemplo del podman-lab ...]
$ podman history localhost/lab-app:1.0
```

## Verifica

Deja `localhost/lab-app:1.0` construida y `lab-app` corriendo en el 5000. Desde la carpeta del ejercicio:

```console
$ bash check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐⭐ Añade un `ARG VERSION=dev` que se guarde en una variable de entorno `APP_VERSION` y constrúyelo con `--build-arg VERSION=2.0`.
2. ⭐⭐⭐ Añade un `HEALTHCHECK` a la imagen. Ojo: Podman por defecto crea imágenes en formato **OCI**, que no soporta `HEALTHCHECK`. ¿Qué opción de `podman build` necesitas? Comprueba la salud con `podman healthcheck run`.
3. ⭐⭐ Reescribe el `CMD` como `ENTRYPOINT ["gunicorn"]` + `CMD ["--bind", "[::]:5000", "app:app"]`. ¿Qué cambia al pasar argumentos en `podman run`?
4. ⭐⭐ Construye solo la etapa `build` y mira qué hay en `/venv/bin`.
5. ⭐⭐⭐ ¿Qué tamaño tiene el contexto si quitas el `.containerignore` y creas un `app/.venv` con 100 MB basura? (`dd if=/dev/zero of=app/.venv/basura bs=1M count=100`)

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Un `ARG` solo existe **durante el build** y **en la etapa donde lo declaras**: declarar uno al principio del archivo no lo hace visible en la etapa final. Y para que llegue al contenedor, cópialo a un `ENV`.
- **2.** `podman build --help | grep -i format`. La instrucción es `HEALTHCHECK CMD comando`: la imagen es Alpine, así que trae `wget`, y la app tiene una ruta `/health`.
- **3.** Con `ENTRYPOINT`, lo que escribes después de la imagen en `podman run` ya no reemplaza el programa… Prueba `podman run --rm IMAGEN --version` antes y después.
- **4.** `podman build --help | grep -i target`. Las etapas tienen nombre: `FROM … AS build`.
- **5.** Mira qué ignora `app/.containerignore` y fíjate en el principio de la salida de `podman build`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** En la etapa final, `ARG VERSION=dev` y debajo `ENV APP_VERSION=$VERSION`. Compruébalo con `podman run --rm IMAGEN sh -c 'echo $APP_VERSION'`.
- **2.** `HEALTHCHECK CMD wget -qO- http://127.0.0.1:5000/health || exit 1` y `podman build --format docker …`.
- **3.** Ahora `podman run IMAGEN --version` ejecuta `gunicorn --version`; para cambiar el programa hace falta `--entrypoint`.
- **4.** `podman build --target build -t localhost/lab-app:build app` y `podman run --rm localhost/lab-app:build ls /venv/bin`.
- **5.** Renombra `.containerignore`, crea la basura y reconstruye; luego deshazlo todo (`rm -rf app/.venv` y vuelve a poner el nombre).

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ podman rm -f lab-app
$ podman rmi localhost/lab-app:naive localhost/lab-app:1.1
$ cd ../..
$ pwd
/home/tu/…/workshops/podman
```

⚠️ **No borres `localhost/lab-app:1.0`**: la usan los ejercicios siguientes.

## Resumen

| Comando / instrucción | Para qué |
|---|---|
| `podman build -t NOMBRE:TAG [-f FILE] CONTEXTO` | Construir |
| `FROM ... AS etapa` + `COPY --from=etapa` | Multi-stage |
| `USER` | No correr como root |
| `ARG` / `--build-arg` | Parámetros de build |
| `--target ETAPA` | Construir solo hasta una etapa |
| `--no-cache` | Ignorar la caché |
| `--format docker` | Formato Docker (soporta HEALTHCHECK, SHELL…) |
