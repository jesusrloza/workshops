# Soluciones · 04

**1.**
```console
$ podman run -d --name lab-web-local -p 127.0.0.1:9090:80 docker.io/library/nginx:1.29-alpine
$ podman port lab-web-local
80/tcp -> 127.0.0.1:9090
```

**2.** Dos contenedores, mismo puerto **interno**, distinto puerto **del host**:
```console
$ podman run -d --name lab-web-a -p 8081:80 -v ./exercises/04-puertos-web/site:/usr/share/nginx/html:ro,Z docker.io/library/nginx:1.29-alpine
$ podman run -d --name lab-web-b -p 8082:80 -v ./exercises/04-puertos-web/site:/usr/share/nginx/html:ro,Z docker.io/library/nginx:1.29-alpine
```

**3.** La config por defecto de nginx tiene la línea `error_page 404` **comentada**, así que un `404.html` no basta: hay que montar una config que la active, [`nginx-404.conf`](../nginx-404.conf), en lugar de la original.
```console
$ echo '<h1>🦭 Aquí no hay nada</h1>' > exercises/04-puertos-web/site/404.html
$ podman run -d --name lab-web-404 -p 8083:80 \
    -v ./exercises/04-puertos-web/site:/usr/share/nginx/html:ro,Z \
    -v ./exercises/04-puertos-web/nginx-404.conf:/etc/nginx/conf.d/default.conf:ro,Z \
    docker.io/library/nginx:1.29-alpine
$ curl -si localhost:8083/no-existe | head -1
HTTP/1.1 404 Not Found
$ curl -s localhost:8083/no-existe
<h1>🦭 Aquí no hay nada</h1>
$ podman rm -f lab-web-404
```

**4.**
```console
$ podman run -d --name lab-udp -p 5353:53/udp docker.io/library/alpine:3.22 nc -lu -p 53
$ podman port lab-udp
53/udp -> 0.0.0.0:5353
```
