# Soluciones · 06

**1. ARG**
```dockerfile
# en la etapa final, antes de CMD
ARG VERSION=dev
ENV APP_VERSION=$VERSION
```
```console
$ podman build --build-arg VERSION=2.0 -t localhost/lab-app:2.0 app
$ podman run --rm localhost/lab-app:2.0 sh -c 'echo $APP_VERSION'
2.0
```
`ARG` solo existe durante el build; por eso lo copiamos a un `ENV`.

**2. HEALTHCHECK**
```dockerfile
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://127.0.0.1:5000/health || exit 1
```
```console
$ podman build --format docker -t localhost/lab-app:health app
$ podman run -d --name lab-health localhost/lab-app:health
$ podman healthcheck run lab-health && echo sano
$ podman ps --format '{{.Names}} {{.Status}}'
lab-health Up 40 seconds (healthy)
```
Sin `--format docker` verás: `HEALTHCHECK is not supported for OCI image format and will be ignored`. Alternativa sin tocar la imagen: `podman run --health-cmd 'wget -qO- http://127.0.0.1:5000/health' ...`.

**3. ENTRYPOINT + CMD**
```dockerfile
ENTRYPOINT ["gunicorn"]
CMD ["--bind", "[::]:5000", "app:app"]
```
Ahora lo que pasas en `podman run IMG ...` reemplaza solo los **argumentos**: `podman run IMG --version` ejecuta `gunicorn --version`. Para cambiar el ejecutable usa `--entrypoint sh`.

**4.**
```console
$ podman build --target build -t localhost/lab-app:build app
$ podman run --rm localhost/lab-app:build ls /venv/bin
```

**5.** Sin `.containerignore`, verás que el build tarda más al principio ("copying context") y que `COPY . .` del naive mete los 100 MB en la imagen. Con `.containerignore` (que ignora `.venv/`) no. Borra la basura después: `rm -rf app/.venv`.
