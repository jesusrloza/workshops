# Soluciones · 08

**1. Generador de tráfico**
```console
$ podman run -d --pod lab-pod --name lab-pod-trafico docker.io/library/alpine:3.22 \
    sh -c 'while true; do wget -qO- 127.0.0.1:5000 >/dev/null; sleep 5; done'
$ watch -n 5 "curl -s localhost:5000 | grep Visitas"
$ podman rm -f lab-pod-trafico
```

**2.**
```console
$ podman pod create --name lab-sin-infra --infra=false -p 7000:80
Error: you must have an infra container to publish port bindings to the host
$ podman pod create --name lab-sin-infra --infra=false
$ podman pod rm lab-sin-infra
```
Sin infra no hay quien "sostenga" los namespaces compartidos, así que no se pueden publicar puertos ni compartir red.

**3.** `podman ps -a --filter pod=lab-pod --format '{{.Names}}'`

**4.**
```console
$ podman pod inspect -f '{{.SharedNamespaces}}' lab-pod
[ipc net uts]
```
`net` (red/puertos), `uts` (hostname) e `ipc` (memoria compartida). **No** `pid`: cada contenedor ve solo sus procesos (se puede activar con `--share pid`).
