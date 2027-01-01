# 🦭 Podman Lab

Laboratorio práctico para aprender **Podman** desde lo básico hasta pods, Kubernetes YAML, Compose y servicios de systemd con Quadlet. Pensado para quien ya usó Docker un poco y quiere dominar Podman.

Cada ejercicio trae:

- 📖 **Guía paso a paso** con el comando exacto, la salida que deberías ver y por qué.
- ✅ **`check.sh`** que verifica automáticamente que lo hiciste bien (y te da pistas si no).
- 🧩 **Retos** para practicar sin guía, con **soluciones** en `solution/`.
- 🧹 **Limpieza** para dejar tu máquina como estaba.

## Empieza aquí

```console
$ bash scripts/doctor.sh                     # ¿está lista tu máquina?
$ xdg-open docs/index.html                   # abre la guía visual en el navegador
```

La guía HTML (`docs/`) tiene diagramas, botones para copiar comandos y una checklist que guarda tu progreso en el navegador. Las mismas guías se leen en Markdown directamente en cada carpeta de `exercises/`.

## Ruta de aprendizaje

| # | Módulo | Aprenderás | Tiempo |
|---|---|---|---|
| 00 | [Conceptos](docs/md/00-conceptos.md) | Imagen vs contenedor, capas, registries, rootless, daemonless | 10 min |
| 00b | [Shell mínima](exercises/00b-shell/README.md) | Lo que el taller asume de la terminal: `\|`, `$?`, variables, **comillas**, `sh -c`, `>` | 20 min |
| 01 | [Alpine interactivo](exercises/01-alpine-interactivo/README.md) | `pull`, `run -it`, detach/attach, `start -ai` | 15 min |
| 02 | [Ciclo de vida](exercises/02-ciclo-de-vida/README.md) | `run -d`, `logs`, `exec`, `inspect`, señales, `--init` | 20 min |
| 03 | [Imágenes](exercises/03-imagenes/README.md) | tags, digests, capas, `save`/`load`, `commit` | 20 min |
| 04 | [Puertos y web](exercises/04-puertos-web/README.md) | `-p`, nginx con tu HTML, puertos en rootless | 15 min |
| 05 | [Volúmenes](exercises/05-volumenes/README.md) | named volumes, bind mounts, Postgres persistente, UIDs y `unshare` | 25 min |
| 06 | [Containerfile](exercises/06-containerfile/README.md) | Construir una app Flask: caché, multi-stage, no-root | 30 min |
| 07 | [Redes](exercises/07-redes/README.md) | Redes con DNS, app + Redis por nombre, aislamiento | 20 min |
| 08 | [Pods](exercises/08-pods/README.md) | Contenedores que comparten `localhost` | 20 min |
| 09 | [Kube YAML](exercises/09-kube-yaml/README.md) | `kube generate` / `kube play`, ConfigMap, PVC | 25 min |
| 10 | [Compose](exercises/10-compose/README.md) | `podman-compose`, stack en un archivo | 20 min |
| 11 | [Quadlet / systemd](exercises/11-quadlet-systemd/README.md) | Contenedores como servicios, linger, auto-update | 30 min |
| 12 | [Reto final](exercises/12-reto-final/README.md) | Todo junto, sin guía | 45–90 min |

Referencia: [cheat sheet de comandos](docs/md/cheatsheet.md) · [glosario](docs/md/glosario.md) · [problemas frecuentes](docs/md/troubleshooting.md) · [guía del facilitador](docs/md/facilitador.md)

## Estructura

```text
podman/
├── README.md               ← estás aquí
├── docs/
│   ├── index.html          ← portada de la guía visual (ábrela en el navegador)
│   ├── *.html              ← una página por módulo (GENERADAS, no editar a mano)
│   ├── md/                 ← conceptos, cheat sheet, glosario, troubleshooting y guía del facilitador
│   └── assets/             ← diagramas SVG y copia de los CSS/JS comunes (_shared/assets)
├── exercises/
│   └── NN-nombre/
│       ├── README.md       ← la guía del ejercicio (fuente de verdad)
│       ├── check.sh        ← verificación automática (--pre: ¿puedo empezar?)
│       ├── solution/       ← soluciones de los retos
│       └── …               ← archivos del ejercicio (app, YAML, Quadlet…)
└── scripts/
    ├── doctor.sh           ← comprueba tu instalación
    ├── cleanup.sh          ← borra todo lo creado por el lab
    ├── lib.sh              ← funciones de los check.sh (lo común, en _shared/lib/check.sh)
    ├── build-docs.py       ← regenera docs/*.html desde los Markdown (llama a _shared/)
    ├── test-workshop.py    ← ejecuta el taller entero y sus check.sh (llama a _shared/)
    └── gen-diagrams.py     ← regenera los diagramas SVG
```

## Convenciones del lab

- **Trabaja desde la carpeta `podman/`.** Todos los comandos asumen que estás aquí (`cd workshops/podman`). Los ejercicios 06 y 10 se hacen dentro de su propia carpeta: lo avisan al principio y su limpieza te devuelve con `cd ../..`. Si te pierdes, `pwd` te dice dónde estás.
- **Tu salida no será idéntica.** IDs, fechas, tiempos, tamaños y versiones cambian de una máquina a otra; fíjate en la *forma* de la salida, no en los valores exactos.
- **Rootless siempre:** nunca uses `sudo podman` en estos ejercicios.
- **Nombres completos de imagen** (`docker.io/library/alpine:3.22`): funcionan en cualquier distro sin configurar nada.
- Todo lo que crea el lab empieza por **`lab-`** (contenedores, pods, volúmenes, redes, imágenes `localhost/lab-*`). Así `scripts/cleanup.sh` borra solo lo del lab:

  ```console
  $ bash scripts/cleanup.sh            # pregunta antes de borrar
  $ bash scripts/cleanup.sh -y --images
  ```

- **Retos con dificultad y pistas.** Cada ejercicio acaba con retos sin guía: ⭐ aplica lo que acabas de ver, ⭐⭐ necesitas una opción nueva (búscala con `--help`), ⭐⭐⭐ combina varias piezas o investiga. Si te atascas, abre **Pista 1** (qué buscar) antes que **Pista 2** (casi la respuesta), y esta antes que la solución.
- Los ejercicios 06, 07, 08 y 10 usan el puerto **5000**: limpia el anterior antes de pasar al siguiente. Para saber si puedes empezar un ejercicio, ejecuta su `check.sh --pre`: te dice qué estorba y cómo quitarlo.
- El ejercicio 06 construye `localhost/lab-app:1.0`, que usan los ejercicios 07–12.

## Requisitos

- Saber moverte un poco por la terminal. Si `sh -c '…'`, `$(…)` o `>>` no te dicen nada, haz antes el módulo [00b · Shell mínima](exercises/00b-shell/README.md).
- Linux con **Podman 5.x** (probado con Podman 5.7.0 en Ubuntu 26.04, rootless, cgroups v2, netavark + pasta).
- `podman-compose` (ejercicio 10), `curl`, `python3` (solo para regenerar la doc) y systemd de usuario (ejercicio 11).
- Conexión a internet para descargar imágenes de `docker.io`.

## Editar la documentación

Las guías viven en Markdown (`exercises/*/README.md` y `docs/md/*.md`). Tras editarlas, regenera el HTML:

```console
$ python3 scripts/build-docs.py
```

En el HTML, la primera aparición de cada término del [glosario](docs/md/glosario.md) en cada página muestra su definición al pasar el ratón o tocarlo. Para añadir un término, escríbelo en el glosario: `### Término`, una línea opcional `*También:*` con sus variantes entre comillas invertidas, y un párrafo. Un bloque de código `anatomia` (primera línea, el comando; las siguientes, `pieza → explicación`) se dibuja con cada pieza numerada y coloreada.

Para comprobar que el taller sigue funcionando con una versión nueva de Podman, ejecútalo entero en una VM limpia:

```console
$ python3 scripts/test-workshop.py --dry-run          # qué ejecutaría, sin ejecutar
$ python3 scripts/test-workshop.py --yes --report /tmp/informe.md
```

Para cambiar un diagrama, edita `scripts/gen-diagrams.py` y ejecuta `python3 scripts/gen-diagrams.py docs/assets/diagrams`.
