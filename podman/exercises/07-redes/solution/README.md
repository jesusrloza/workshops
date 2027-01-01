# Soluciones · 07

**1.**
```console
$ podman network create --subnet 10.123.0.0/24 lab-red-fija
$ podman run --rm --network lab-red-fija --ip 10.123.0.50 docker.io/library/alpine:3.22 ip -o -4 addr show eth0
```

**2.**
```console
$ podman rm -f lab-redis lab-app
$ podman run -d --name lab-redis --network lab-net --network-alias cache docker.io/library/redis:8-alpine
$ podman run -d --name lab-app --network lab-net -p 5000:5000 -e REDIS_HOST=cache localhost/lab-app:1.0
$ curl -s localhost:5000 | grep Visitas
```

**3.**
```console
$ podman network create --internal lab-interna
$ podman run --rm --network lab-interna docker.io/library/alpine:3.22 apk update
WARNING: fetching https://dl-cdn.alpinelinux.org/...: DNS: transient error (try again later)
$ podman network rm lab-interna
```

**4.**
```console
$ podman network disconnect lab-net lab-redis
$ curl -s localhost:5000 | grep Visitas
<p>Visitas: <b>error hablando con Redis en 'lab-redis': ConnectionError</b></p>
$ podman network connect lab-net lab-redis   # para volver
```
