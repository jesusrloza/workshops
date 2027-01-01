# Problemas frecuentes (troubleshooting)

> Los errores que más vas a ver con Podman rootless y cómo resolverlos.

## "short-name resolution enforced" / me pregunta de qué registry descargar

```text
Error: short-name "nginx" did not resolve to an alias and no unqualified-search registries are defined in "/etc/containers/registries.conf"
```

**Causa:** usaste un nombre corto (`nginx`) y Podman no sabe en qué registry buscarlo.

**Solución:** usa el nombre completo: `docker.io/library/nginx:1.29-alpine`. O añade en `~/.config/containers/registries.conf`:

```toml
unqualified-search-registries = ["docker.io"]
```

## No puedo publicar el puerto 80 (o cualquiera < 1024)

```text
Error: pasta failed with exit code 1:
Listen failed for HOST TCP port */80: Permission denied
```

**Causa:** en rootless no puedes abrir puertos privilegiados.

**Solución:** usa `-p 8080:80`. Si de verdad necesitas el 80: `sudo sysctl net.ipv4.ip_unprivileged_port_start=80` (y persístelo en `/etc/sysctl.d/`).

## `curl localhost:PUERTO` da "Connection reset by peer" pero `127.0.0.1` funciona

**Causa:** `localhost` resuelve primero a IPv6 (`::1`) y la app del contenedor solo escucha en IPv4 (`0.0.0.0`).

**Solución:** que la app escuche en `[::]` (dual stack), como hace `lab-app` (`gunicorn --bind [::]:5000`), o usa `127.0.0.1` en lugar de `localhost`.

## `curl` no devuelve nada (o da "Connection reset by peer") justo después de arrancar

El contenedor está `Up`, pero el programa de dentro (nginx, gunicorn, Redis…) tarda un instante en escuchar. Pasa sobre todo si pegas a la vez el `podman run -d` y el `curl`. Espera un segundo y repite el `curl`. Si sigue fallando, mira qué dice el programa:

```console
$ podman logs NOMBRE
```

## "address already in use" al arrancar un contenedor

```text
Error: rootlessport listen tcp 0.0.0.0:5000: bind: address already in use
```

**Causa:** otro contenedor (o programa) ya usa ese puerto en tu máquina.

**Solución:** encuentra quién: `podman ps --format '{{.Names}} {{.Ports}}'` y `ss -ltnp | grep 5000`. Borra el contenedor viejo o usa otro puerto. En este lab, los ejercicios 06, 07, 08 y 10 usan el **5000**: limpia uno antes de empezar el siguiente. Más fácil: `bash exercises/NN-*/check.sh --pre` te dice qué contenedor o pod ocupa cada puerto que necesita ese ejercicio, y cómo liberarlo.

## Permission denied al escribir en un bind mount

**Causa:** el proceso del contenedor corre con un UID distinto de 0, que en el host se mapea a un *subuid* (p. ej. 100999) sin permisos en tu carpeta.

**Soluciones** (ejercicio 05):
- `--userns=keep-id` → tu UID es el mismo dentro y fuera.
- `podman unshare chown UID:GID carpeta` → da la carpeta al UID del contenedor.
- En Fedora/RHEL, si ves `Permission denied` incluso como root del contenedor: es **SELinux**, añade `:Z` al volumen.

## No puedo borrar archivos que creó un contenedor

```text
rm: cannot remove 'x': Permission denied
```

**Causa:** son de un subuid.

**Solución:** `podman unshare rm -rf carpeta`.

## "cannot find UID/GID for user" o errores de `newuidmap`

**Causa:** tu usuario no tiene rangos en `/etc/subuid` / `/etc/subgid`.

**Solución:**

```console
$ sudo usermod --add-subuids 100000-165535 --add-subgids 100000-165535 $USER
$ podman system migrate
```

## El contenedor tarda 10 segundos en detenerse

**Causa:** el PID 1 no maneja SIGTERM; Podman espera el *timeout* y manda SIGKILL.

**Solución:** `--init`, `stop -t 2`, o que el programa maneje la señal (ejercicio 02).

## Mi contenedor no arranca tras reiniciar la máquina

**Causa:** no hay daemon; `--restart always` no sobrevive a un reinicio.

**Solución:** Quadlet + `loginctl enable-linger $USER` (ejercicio 11).

## Mi archivo Quadlet no genera ningún servicio

```text
Unit lab-web.service not found.
```

**Causa:** error de sintaxis en el `.container`, ruta equivocada, o faltó `daemon-reload`.

**Solución:**

```console
$ ls ~/.config/containers/systemd/
$ /usr/libexec/podman/quadlet -dryrun -user     # muestra el error
$ systemctl --user daemon-reload
```

## `systemctl --user enable` falla con "transient or generated"

Es normal: los servicios de Quadlet se activan con la sección `[Install] WantedBy=default.target` del archivo, no con `enable`.

## HEALTHCHECK ignorado al construir

```text
HEALTHCHECK is not supported for OCI image format and will be ignored. Must use `docker` format
```

**Solución:** `podman build --format docker ...` o define el healthcheck al correr: `podman run --health-cmd '...'`.

## Avisos "rootless netns: kill network process: permission denied" al borrar

En algunos entornos aparece al borrar contenedores o pods con red. Si después `podman ps -a` ya no muestra el contenedor, el borrado sí se hizo y puedes ignorar el aviso. Si persiste algo, `podman system migrate` o cerrar sesión y volver a entrar suele arreglarlo.

## Las imágenes de `sudo podman` no aparecen en `podman` (o al revés)

Son almacenes **separados**: root usa `/var/lib/containers`, tu usuario `~/.local/share/containers`. En este lab **nunca** uses `sudo podman`.

## Me quedé sin espacio

```console
$ podman system df
$ podman container prune
$ podman image prune -a
$ podman volume prune
$ bash scripts/cleanup.sh --images     # solo lo del lab
```

## Último recurso

```console
$ podman system reset
```

⚠️ Borra **todas** tus imágenes, contenedores, volúmenes y redes de Podman (de tu usuario).
