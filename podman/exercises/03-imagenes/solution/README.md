# Soluciones · 03

**1.** `podman images --format '{{.Repository}}:{{.Tag}}'`

**2.**
```console
$ podman image inspect --format '{{len .RootFS.Layers}}' docker.io/library/python:3.13-alpine
4
```

**3.**
```console
$ podman pull --arch arm64 docker.io/library/alpine:3.21
$ podman image inspect --format '{{.Architecture}}' docker.io/library/alpine:3.21
arm64
$ podman run --rm docker.io/library/alpine:3.21 true
WARNING: image platform (linux/arm64/v8) does not match the expected platform (linux/amd64)
{"msg":"exec container process `/bin/true`: Exec format error","level":"error",...}
$ podman rmi docker.io/library/alpine:3.21
```
Una imagen local solo puede tener **una** arquitectura por nombre: por eso usamos otro tag. Si por error lo hiciste con `3.22`, recupérala con `podman pull --arch amd64 docker.io/library/alpine:3.22` (o `arm64` si tu máquina es ARM; `uname -m` te lo dice). Para *ejecutar* imágenes de otra arquitectura necesitas emulación (`qemu-user-static`).

**4.**
```console
$ podman images --sort size --format '{{.Size}}\t{{.Repository}}:{{.Tag}}' | tail -1
```
(`--sort size` ordena de menor a mayor, así que la última es la más grande.)
