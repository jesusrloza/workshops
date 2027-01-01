# Cheat sheet de comandos Podman

> Todo lo del lab en una página. 🐳 = igual que en Docker (cambia `docker` por `podman`).

## Imágenes 🐳

| Comando | Qué hace |
|---|---|
| `podman pull docker.io/library/alpine:3.22` | Descargar |
| `podman images` · `podman images --format '{{.Repository}}:{{.Tag}}'` | Listar |
| `podman search [--list-tags] TÉRMINO` | Buscar en registries |
| `podman image inspect IMG` · `--format '{{.Config.Cmd}}'` | Metadatos |
| `podman history IMG` · `podman image tree IMG` | Capas |
| `podman tag SRC localhost/nombre:tag` | Otro nombre |
| `podman build -t localhost/app:1.0 [-f Containerfile] .` | Construir |
| `podman save -o f.tar IMG` · `podman load -i f.tar` | Exportar / importar |
| `podman login REGISTRY` · `podman push IMG REGISTRY/usuario/img:tag` | Publicar |
| `podman rmi IMG` · `podman image prune [-a]` | Borrar |

## Contenedores 🐳

| Comando | Qué hace |
|---|---|
| `podman run -it --rm IMG sh` | Sesión interactiva desechable |
| `podman run -d --name N -p 8080:80 IMG` | En segundo plano con puerto |
| `podman run -e VAR=v -v vol:/ruta --init --restart on-failure IMG` | Opciones comunes |
| `podman ps` · `podman ps -a` · `--format` · `--filter name=lab-` | Listar |
| `podman logs [-f] [--tail N] [--since 10m] N` | Logs |
| `podman exec -it N sh` | Entrar a uno que corre |
| `podman attach N` · Ctrl-P Ctrl-Q | Conectar / soltar |
| `podman stop [-t S] N` · `start [-ai]` · `restart` · `kill` · `pause` | Ciclo de vida |
| `podman inspect --format '{{.State.Status}}' N` | Datos concretos |
| `podman top N` · `podman stats [--no-stream]` | Procesos / recursos |
| `podman diff N` · `podman cp N:/ruta ./local` | Cambios / copiar archivos |
| `podman port N` | Puertos publicados |
| `podman rm [-f] N` · `podman container prune` | Borrar |

## Volúmenes 🐳

| Comando | Qué hace |
|---|---|
| `podman volume create/ls/inspect/rm V` | Gestionar |
| `-v V:/ruta[:ro]` | Named volume |
| `-v ./dir:/ruta[:ro,Z]` | Bind mount (`Z` = SELinux) |
| `--mount type=volume,source=V,target=/ruta` | Sintaxis larga |
| `--tmpfs /tmp:size=64m` | En RAM |
| `podman volume export V -o f.tar` · `import V f.tar` | Backup |

## Redes 🐳

| Comando | Qué hace |
|---|---|
| `podman network create N` | Red con DNS |
| `--network N [--network-alias A]` | Conectar al crear |
| `podman network connect/disconnect N CONT` | En caliente |
| `podman network ls/inspect/rm/prune` | Gestionar |
| `--network none` · `--network host` | Sin red / red del host |

## Pods 🦭 (solo Podman)

| Comando | Qué hace |
|---|---|
| `podman pod create --name P -p 5000:5000` | Crear (puertos aquí) |
| `podman run -d --pod P IMG` · `--pod new:P` | Añadir contenedor |
| `podman pod ps` · `podman ps --pod` | Listar |
| `podman pod top/stats/inspect/logs P` | Observar |
| `podman pod start/stop/restart P` · `pod rm -f P` | Ciclo de vida |

## Kubernetes YAML 🦭

| Comando | Qué hace |
|---|---|
| `podman kube generate POD [--service] [-f f.yaml]` | Pod → YAML |
| `podman kube play f.yaml` · `--replace` | YAML → pod |
| `podman kube down [--force] f.yaml` | Bajar (`--force` borra volúmenes) |

## Compose

| Comando | Qué hace |
|---|---|
| `podman-compose up -d [--build]` | Levantar |
| `podman-compose ps` · `logs [-f] SVC` · `exec SVC cmd` | Observar |
| `podman-compose down [-v]` | Bajar |

## Quadlet / systemd 🦭

| Comando | Qué hace |
|---|---|
| `~/.config/containers/systemd/X.container` (`.kube`, `.pod`, `.volume`, `.network`, `.build`) | Archivos Quadlet |
| `systemctl --user daemon-reload` | Regenerar servicios |
| `systemctl --user start/stop/status X.service` | Controlar |
| `journalctl --user -u X.service -f` | Logs |
| `/usr/libexec/podman/quadlet -dryrun -user` | Depurar |
| `loginctl enable-linger $USER` | Correr sin sesión |
| `podman auto-update [--dry-run]` | Actualizar imágenes |

## Sistema y rootless 🦭

| Comando | Qué hace |
|---|---|
| `podman info` · `podman version` | Diagnóstico |
| `podman system df` | Espacio usado |
| `podman system prune [-a] [--volumes]` | Limpieza general (¡cuidado!) |
| `podman unshare CMD` | Ejecutar como el "root" del contenedor |
| `podman unshare cat /proc/self/uid_map` | Ver el mapeo de UIDs |
| `--userns=keep-id` | Tu UID igual dentro y fuera |
| `podman system migrate` | Tras cambiar subuid/subgid |
| `podman system reset` | ⚠️ Borra **todo** el almacenamiento de Podman |

## Plantillas `--format`

`--format` usa **plantillas de Go**: lo que va entre `{{ }}` se sustituye por datos; el resto se imprime tal cual. Lo difícil no es la sintaxis, sino saber **cómo se llama el campo**. Para eso:

### 1. Descubre los campos

```console
$ podman inspect lab-reloj | less                       # todo el JSON (busca con /)
$ podman inspect --format '{{json .State}}' lab-reloj   # solo una rama
{"OciVersion":"1.2.1","Status":"running","Running":true,"Paused":false,...}
$ podman inspect --format '{{.State.Status}}' lab-reloj # el camino en el JSON = el campo
running
$ podman ps --format '{{json .}}'                        # ps, images… tienen OTROS campos
{"AutoRemove":false,"Command":["sleep","60"],"Created":"2026-12-07T13:57:05",...}
```

La regla: si en el JSON ves `"State": {"Status": "running"}`, el campo es `.State.Status`. Los campos empiezan **siempre por mayúscula**, aunque el JSON de `images` los muestre en minúscula (`"repository"` → `{{.Repository}}`); si te equivocas, el error te lo dice: `can't evaluate field repository`.

### 2. Las piezas

| Pieza | Para qué | Ejemplo |
|---|---|---|
| `{{.A.B}}` | Un valor | `{{.State.Status}}` |
| `{{json .A}}` | Ver una rama entera (para explorar) | `{{json .Config.Env}}` |
| `{{len .A}}` | Cuántos elementos tiene una lista | `{{len .RootFS.Layers}}` |
| `{{index .A "clave"}}` | Un valor de un mapa (labels, anotaciones…) | `{{index .Config.Labels "lab"}}` |
| `{{range .A}}…{{end}}` | Repetir por cada elemento de una lista | `{{range .Mounts}}{{.Destination}} {{end}}` |
| `{{range $k, $v := .A}}…{{end}}` | Recorrer un mapa (clave y valor) | `{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}` |
| `{{println}}` | Salto de línea (útil dentro de `range`) | `{{range .Config.Env}}{{.}}{{println}}{{end}}` |
| `table` + `\t` | Tabla con encabezados (`ps`, `images`, `volume ls`…) | `'table {{.Names}}\t{{.Status}}'` |

Dentro de `range`, `.` es **el elemento actual**, no el contenedor.

> ⚠️ **Comillas simples siempre.** Con comillas dobles, tu shell sustituye `$k` o `$v` (que en tu shell están vacías) antes de que Podman vea la plantilla, y la plantilla se rompe. Ver [07, paso 6](../../exercises/07-redes/README.md) y [00b, paso 6](../../exercises/00b-shell/README.md).

### 3. Recetas

```console
$ podman ps -a --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'
$ podman inspect --format '{{.NetworkSettings.IPAddress}}' N
$ podman inspect --format '{{range .Mounts}}{{.Source}} -> {{.Destination}}{{println}}{{end}}' N
$ podman inspect --format '{{json .Config.Env}}' N
$ podman image inspect --format '{{len .RootFS.Layers}} capas' IMG
$ podman images --format '{{.Size}}\t{{.Repository}}:{{.Tag}}' --sort size
```

## Docker → Podman

| Docker | Podman |
|---|---|
| `sudo systemctl start docker` | (nada: no hay daemon) |
| `docker run ...` | `podman run ...` |
| `Dockerfile` | `Containerfile` (o `Dockerfile`) |
| `docker compose` | `podman-compose` / `podman compose` |
| `restart: always` + dockerd | Quadlet + systemd |
| `docker swarm` / k8s | `podman kube play` / Kubernetes |
| `/var/run/docker.sock` | `podman system service` → `$XDG_RUNTIME_DIR/podman/podman.sock` |
| grupo `docker` (≈ root) | rootless por defecto |
