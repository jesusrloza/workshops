# 07 · Redes: contenedores que se hablan por nombre

> **Objetivo:** conectar la app del ejercicio 06 con un Redis usando una red propia de Podman, donde los contenedores se encuentran por **nombre** gracias al DNS interno.

**Tiempo:** 20 min · **Conceptos:** `network create/ls/inspect/connect/rm`, DNS (aardvark-dns), red por defecto `podman`, `--network none|host`, aislamiento entre redes

**Requisito:** la imagen `localhost/lab-app:1.0` del ejercicio 06.

![Red con DNS](../../docs/assets/diagrams/network.svg)

## Antes de empezar

```console
$ bash exercises/07-redes/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — La red por defecto NO tiene DNS

```console
$ podman network ls
NETWORK ID    NAME        DRIVER
2f259bab93aa  podman      bridge
$ podman run -d --name lab-r0 docker.io/library/redis:8-alpine
$ podman run --rm docker.io/library/alpine:3.22 ping -c1 -W1 lab-r0
ping: bad address 'lab-r0'
$ podman rm -f lab-r0
```

Todos los contenedores sin `--network` van a la red `podman`, pero en ella **no se resuelven nombres**.

> 🐳 **En Docker era…** igual: la red `bridge` por defecto tampoco tiene DNS. La solución es la misma: una red creada por ti.

### Paso 2 — Crea tu red

```console
$ podman network create lab-net
lab-net
$ podman network inspect --format '{{range .Subnets}}{{.Subnet}} gw={{.Gateway}}{{end}} dns={{.DNSEnabled}}' lab-net
10.89.0.0/24 gw=10.89.0.1 dns=true
```

Las redes nuevas tienen `dns_enabled: true`: un servidor DNS (`aardvark-dns`) en el gateway `10.89.0.1` responde con los nombres de los contenedores.

### Paso 3 — Arranca Redis en la red

```console
$ podman run -d --name lab-redis --network lab-net docker.io/library/redis:8-alpine
$ podman run --rm --network lab-net docker.io/library/alpine:3.22 getent hosts lab-redis
10.89.0.2    lab-redis.dns.podman  lab-redis
$ podman run --rm --network lab-net docker.io/library/alpine:3.22 cat /etc/resolv.conf
search dns.podman .
nameserver 10.89.0.1
```

Fíjate: **no** publicamos el puerto de Redis (`-p`). Solo es accesible desde dentro de `lab-net`. Eso es bueno: la base de datos no queda expuesta.

### Paso 4 — Conecta la app

```console
$ podman run -d --name lab-app --network lab-net -p 5000:5000 \
    -e REDIS_HOST=lab-redis localhost/lab-app:1.0
$ curl -s localhost:5000 | grep Visitas
<p>Visitas: <b>1</b></p>
$ curl -s localhost:5000 | grep Visitas
<p>Visitas: <b>2</b></p>
```

```anatomia
podman run -d --name lab-app --network lab-net -p 5000:5000 -e REDIS_HOST=lab-redis localhost/lab-app:1.0
--network lab-net                  → la conecta a tu red, que tiene DNS: desde ahí encuentra a `lab-redis` por su nombre
-p 5000:5000                       → publica la app en tu máquina. Redis no publica nada: solo lo usa la app, por dentro de la red
-e REDIS_HOST=lab-redis            → le dice a la app dónde está Redis: un **nombre**, no una IP
localhost/lab-app:1.0              → tu imagen del 06 (`localhost/` = construida en tu máquina, no viene de ningún registry)
```

La app usa el nombre `lab-redis` como host. Abre <http://localhost:5000> y recarga varias veces.

### Paso 5 — Habla con Redis directamente

> 🐚 **Shell · tres prompts distintos:** `$` es tu shell, `/ #` la shell de un contenedor y `127.0.0.1:6379>` es `redis-cli`, el cliente interactivo de Redis (una base de datos clave-valor en memoria: `set clave valor` guarda, `get clave` lee). Cada uno entiende sus propios comandos; `exit` sale de ese y vuelves al anterior.

```console
$ podman run --rm --network lab-net docker.io/library/redis:8-alpine redis-cli -h lab-redis get visitas
"2"
$ podman exec -it lab-redis redis-cli
127.0.0.1:6379> set visitas 100
OK
127.0.0.1:6379> exit
$ curl -s localhost:5000 | grep Visitas
<p>Visitas: <b>101</b></p>
```

### Paso 6 — Las redes aíslan

```console
$ podman network create lab-net2
$ podman run --rm --network lab-net2 docker.io/library/alpine:3.22 ping -c1 -W1 lab-redis
ping: bad address 'lab-redis'
```

Un contenedor en `lab-net2` no ve a los de `lab-net`. Pero un contenedor puede estar en **varias** redes:

```console
$ podman network connect lab-net2 lab-redis
$ podman run --rm --network lab-net2 docker.io/library/alpine:3.22 ping -c1 -W1 lab-redis
64 bytes from 10.89.1.2: seq=0 ttl=42 time=0.048 ms
$ podman inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}}={{$v.IPAddress}} {{end}}' lab-redis
lab-net=10.89.0.2 lab-net2=10.89.1.2
```

> 🐚 **Shell · por qué esa plantilla va en comillas simples:** `{{range $k, $v := …}}` recorre las redes guardando el nombre en `$k` y los datos en `$v`. Con comillas **dobles**, tu shell sustituiría `$k` y `$v` por nada (no existen en tu shell) y Podman recibiría una plantilla rota: `Error: template: inspect:1: unexpected "," in range`. Ver [00b, paso 6](../00b-shell/README.md).

Patrón típico: red `frontend` (proxy + app) y red `backend` (app + base de datos). Solo la app está en las dos.

### Paso 7 — Modos especiales

```console
$ podman run --rm --network none docker.io/library/alpine:3.22 ip -o addr
1: lo    inet 127.0.0.1/8 ...
$ podman run --rm --network host docker.io/library/alpine:3.22 ip -o addr
```

- `none`: sin red, solo loopback. Para tareas que no deben tener acceso a nada.
- `host`: comparte la red de tu máquina (sin aislamiento, sin `-p`). Úsalo con cuidado.
- Por defecto en rootless se usa **pasta** para sacar el tráfico a internet sin privilegios.

## Verifica

Deja corriendo `lab-redis` y `lab-app` en `lab-net`:

```console
$ bash exercises/07-redes/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐⭐ Crea una red `lab-red-fija` con subred `10.123.0.0/24` y arranca un contenedor con IP fija `10.123.0.50`.
2. ⭐⭐ Dale a `lab-redis` un **alias** de red `cache` y haz que la app use `REDIS_HOST=cache`.
3. ⭐⭐ Crea una red `--internal` (sin salida a internet) y comprueba que `apk update` falla dentro.
4. ⭐ Desconecta `lab-redis` de `lab-net` sin detenerlo. ¿Qué muestra la app? ¿Cómo lo vuelves a conectar?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `podman network create --help | grep -i subnet` y `podman run --help | grep -- '--ip'`. `/24` significa "las 256 direcciones de `10.123.0.0` a `10.123.0.255`".
- **2.** Busca "alias" en `podman run --help` y en `podman network connect --help`. La app lee `REDIS_HOST` al arrancar, así que tendrás que recrearla.
- **3.** La opción ya está en el enunciado. Usa un Alpine efímero (`--rm`) en esa red.
- **4.** `podman network --help`: hay subcomandos para conectar y desconectar.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `podman network create --subnet 10.123.0.0/24 lab-red-fija` y `podman run --rm --network lab-red-fija --ip 10.123.0.50 IMAGEN ip -o -4 addr show eth0`.
- **2.** `--network-alias cache` en el `run` de Redis, y `-e REDIS_HOST=cache` en el de la app.
- **3.** `podman network create --internal lab-interna` y `podman run --rm --network lab-interna IMAGEN apk update`.
- **4.** `podman network disconnect lab-net lab-redis` y `curl -s localhost:5000 | grep Visitas`. Para volver: `podman network connect lab-net lab-redis`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ podman rm -f lab-app lab-redis
$ podman network rm lab-net lab-net2
```

> 💡 **Tip:** `podman network prune` borra todas las redes sin contenedores (excepto `podman`).

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `podman network create N` | Red nueva con DNS |
| `--network N` | Conectar al crear |
| `podman network connect/disconnect N CONT` | Conectar/desconectar en caliente |
| `podman network inspect N` | Subred, gateway, DNS |
| `--network-alias A` | Nombre extra en el DNS |
| `--network none` / `host` | Sin red / red del host |
