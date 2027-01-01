# Soluciones · 01

**1. Fecha y autoborrado**

```console
$ podman run --rm docker.io/library/alpine:3.22 date
```

**2. Sesión con bash** — instala y lanza en el mismo comando:

```console
$ podman run -it --rm docker.io/library/alpine:3.22 sh -c "apk add --no-cache bash && exec bash"
```

`exec` reemplaza `sh` por `bash`, así bash se convierte en el PID 1. (En el ejercicio 06 aprenderás a crear una imagen que ya traiga bash.)

**3. Comando en un contenedor que corre**

```console
$ podman start lab-alpine         # si estaba detenido (queda corriendo en segundo plano porque tiene -t)
$ podman exec lab-alpine cat /root/nota.txt
$ podman exec -it lab-alpine sh   # o abrir una segunda shell
```

**4. Diferencias**

```console
$ podman diff lab-alpine
C /root
A /root/nota.txt
A /usr/bin/curl
...
```

`A` = añadido, `C` = cambiado, `D` = borrado.

**5. Otras distros**

```console
$ podman run -it --rm docker.io/library/debian:stable-slim bash      # apt
$ podman run -it --rm registry.fedoraproject.org/fedora-minimal sh   # microdnf
```
