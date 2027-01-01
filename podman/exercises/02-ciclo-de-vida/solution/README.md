# Soluciones · 02

**1.** `podman logs --since 10s lab-reloj`

**2.**
```console
$ podman inspect --format '{{.Name}} {{.ImageName}} {{.State.Status}}' lab-reloj
lab-reloj docker.io/library/alpine:3.22 running
```

**3.**
```console
$ podman run --name lab-sale3 docker.io/library/alpine:3.22 sh -c 'exit 3'
$ podman inspect --format '{{.State.ExitCode}}' lab-sale3
3
$ podman rm lab-sale3
```
(También `echo $?` justo después del `run` sin `-d` muestra `3`: Podman propaga el código.)

**4.**
```console
$ podman kill --signal KILL lab-reloj
$ podman inspect --format '{{.State.ExitCode}}' lab-reloj
137
```

**5.** `podman container prune` (pregunta antes) o `podman container prune -f`.
