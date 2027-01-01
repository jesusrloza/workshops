# Soluciones · 05

**1. Backup y restauración**
```console
$ podman volume export lab-datos -o /tmp/lab-datos.tar
$ podman volume create lab-datos-copia
$ podman volume import lab-datos-copia /tmp/lab-datos.tar
$ podman run --rm -v lab-datos-copia:/d docker.io/library/alpine:3.22 cat /d/log.txt
```
Alternativa "clásica" (funciona también en Docker): un contenedor que hace `tar` del volumen hacia un bind mount.
```console
$ podman run --rm -v lab-datos:/src:ro -v /tmp:/backup:Z docker.io/library/alpine:3.22 tar czf /backup/lab-datos.tgz -C /src .
```

**2.** `podman volume ls --filter dangling=true`

**3.**
```console
$ echo "color=azul" > /tmp/lab-app.conf
$ podman run --rm -v /tmp/lab-app.conf:/etc/app.conf:ro,Z docker.io/library/alpine:3.22 cat /etc/app.conf
```

**4.**
```console
$ podman run --rm --tmpfs /tmp:size=64m docker.io/library/alpine:3.22 df -h /tmp
Filesystem   Size  Used Available Use% Mounted on
tmpfs        64.0M    0     64.0M   0% /tmp
```

**5.** Con un **named volume vacío**, Podman *copia* el contenido original de la imagen al volumen la primera vez (por eso ves `nginx.conf`, `conf.d/`… dentro). Con un **bind mount** no: tu carpeta *tapa* la del contenedor.
```console
$ podman run --rm -v lab-nuevo:/etc/nginx docker.io/library/nginx:1.29-alpine ls /etc/nginx
$ podman run --rm -v lab-nuevo:/x docker.io/library/alpine:3.22 ls /x
$ podman volume rm lab-nuevo
```
