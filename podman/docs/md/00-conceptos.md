# 00 · Conceptos: lo que necesitas saber antes de empezar

> **Objetivo:** tener el mapa mental correcto. Si ya usaste Docker, la mayoría te sonará; presta atención a las secciones marcadas con 🦭: ahí es donde Podman es **diferente**.

**Tiempo:** 10 min de lectura · Sin comandos obligatorios

## Imagen vs contenedor

- Una **imagen** es una plantilla **de solo lectura**: un sistema de archivos (en capas) + metadatos (qué comando correr, qué puertos usa, variables de entorno…).
- Un **contenedor** es una imagen **en ejecución** (o detenida): la imagen + una **capa escribible** propia + procesos aislados.

Analogía: la imagen es la **clase**, el contenedor es la **instancia**. De una imagen puedes crear cien contenedores; cada uno tiene su propia capa escribible.

![Capas de una imagen](../assets/diagrams/layers.svg)

## Capas

Cada instrucción de un `Containerfile` que modifica archivos crea una **capa**. Las capas:

- Se **apilan** (overlayfs): la de arriba "tapa" a la de abajo.
- Se **comparten** entre imágenes: si 5 imágenes usan `alpine:3.22` como base, esa capa está **una vez** en disco.
- Se **cachean** al construir: si una capa no cambió, no se vuelve a hacer.

## Registries y nombres de imagen

Un **registry** es un servidor de imágenes (como un GitHub para imágenes). Un nombre completo tiene esta forma:

```text
docker.io / library / alpine : 3.22
└registry┘ └namespace┘ └repo┘  └tag┘
```

| Registry | Ejemplos |
|---|---|
| `docker.io` | Docker Hub: `docker.io/library/nginx` |
| `quay.io` | Red Hat / comunidad: `quay.io/podman/hello` |
| `ghcr.io` | GitHub Container Registry |
| `registry.fedoraproject.org` | Imágenes de Fedora |
| `localhost` | Imágenes que construiste tú (no vienen de ningún registry) |

🦭 **Nombres cortos:** Docker asume siempre `docker.io`. Podman **no asume nada**: consulta `/etc/containers/registries.conf` (`unqualified-search-registries`) y alias en `/etc/containers/registries.conf.d/`. Por eso en este lab usamos **siempre nombres completos** — funcionan en cualquier máquina.

## Qué hace diferente a Podman 🦭

### 1. Sin daemon (*daemonless*)

![Docker vs Podman](../assets/diagrams/daemonless.svg)

- **Docker:** el cliente `docker` le pide todo a un **daemon** (`dockerd`) que corre como **root**. Si el daemon cae, caen todos los contenedores.
- **Podman:** `podman run` crea el contenedor **directamente** (vía `conmon` + `crun`/`runc`) como un proceso hijo tuyo. No hay intermediario.

Consecuencias:
- No hay nada que "arrancar" (`systemctl start docker`): instalas y usas.
- Nadie relanza tus contenedores al reiniciar la máquina → para eso se usa **systemd** (ejercicio 11).

### 2. Rootless por defecto

Corres `podman` como tu usuario normal, **sin sudo**. Dentro del contenedor puedes ser `root`, pero ese "root" es en realidad **tu usuario** en el host.

![User namespaces](../assets/diagrams/userns.svg)

Esto funciona gracias a los **user namespaces** de Linux y a los rangos de `/etc/subuid` y `/etc/subgid`:

```text
tu_usuario:100000:65536
```

= "a `tu_usuario` le pertenecen los UIDs 100000–165535 para usar en contenedores".

| Dentro del contenedor | En tu máquina |
|---|---|
| UID 0 (root) | Tu UID (p. ej. 1000) |
| UID 1 | 100000 |
| UID 999 | 100998 |

Si un atacante escapa del contenedor, solo tiene los permisos de **tu usuario** (o de un UID que ni siquiera existe), no los de root.

Lo verás en acción en el ejercicio 05 (volúmenes y permisos).

### 3. Pods

Podman puede agrupar contenedores en **pods** que comparten red (como en Kubernetes). Docker no tiene este concepto. Ejercicio 08.

### 4. Kubernetes y systemd como ciudadanos de primera

- `podman kube generate` / `podman kube play` → hablan YAML de Kubernetes (ejercicio 09).
- **Quadlet** → contenedores como servicios de systemd (ejercicio 11).

### 5. Compatible con Docker

- La CLI es casi idéntica: `alias docker=podman` funciona en el 90 % de los casos.
- Usa imágenes estándar **OCI**: las de Docker Hub funcionan sin cambios.
- `Dockerfile` y `Containerfile` son lo mismo.
- Tiene una API compatible con Docker (`podman system service`) para herramientas que la necesiten.

## Las piezas por dentro

| Pieza | Qué hace |
|---|---|
| `podman` | La CLI que usas |
| `conmon` | Pequeño monitor que vigila cada contenedor (logs, código de salida) |
| `crun` / `runc` | El *runtime* OCI que crea los namespaces y lanza el proceso |
| `netavark` + `aardvark-dns` | Redes y DNS entre contenedores |
| `pasta` | Red sin privilegios para rootless (sustituye a `slirp4netns`) |
| `buildah` | Motor de `podman build` |
| `skopeo` | Herramienta hermana para copiar/inspeccionar imágenes en registries |

## Dónde se guarda todo (rootless)

| Qué | Dónde |
|---|---|
| Imágenes, contenedores, volúmenes | `~/.local/share/containers/storage/` |
| Configuración de usuario | `~/.config/containers/` (`containers.conf`, `registries.conf`, `storage.conf`) |
| Quadlets de usuario | `~/.config/containers/systemd/` |
| Configuración del sistema | `/etc/containers/` |

> 💡 **Tip:** `podman info` muestra todo esto y mucho más. Con root (`sudo podman`) se usan otras rutas (`/var/lib/containers`): son **dos mundos separados**, las imágenes de uno no se ven en el otro.

## Glosario

Los términos del taller (OCI, namespace, cgroup, tag, digest, contexto de build, subuid, CIDR…) están definidos en el [glosario](glosario.md). En la guía HTML no hace falta ir hasta allí: la primera vez que aparece un término en cada página está subrayado con puntos, y al pasar el ratón o tocarlo ves su definición.

## Siguiente

👉 [00b · Shell mínima](../../exercises/00b-shell/README.md) — si ya te manejas con bash, salta directo a [01 · Alpine interactivo](../../exercises/01-alpine-interactivo/README.md).
