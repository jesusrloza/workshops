# Soluciones · 10

**1 y 2. Proxy inverso + depends_on sano** — ver [`compose.proxy.yaml`](compose.proxy.yaml) y [`proxy.conf`](proxy.conf):

Desde `exercises/10-compose/`:

```console
$ podman-compose down
$ podman-compose -f solution/compose.proxy.yaml up -d
$ curl -s localhost:8080 | grep Visitas
$ podman-compose -f solution/compose.proxy.yaml down
```

**3.** Con `--in-pod false` no se crea `pod_lab-compose`: cada servicio es un contenedor suelto en la red `lab-compose_default` (igual que en Docker). Los nombres DNS siguen funcionando porque es la red la que da DNS, no el pod.

**4.** Sí: el stack vive en el pod `pod_lab-compose`:
```console
$ podman kube generate pod_lab-compose -f /tmp/lab-compose.yaml
```
(Existen también herramientas como `kompose` para convertir compose → Kubernetes.)
