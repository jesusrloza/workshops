# 04 · Puertos: tu primer servidor web

> **Objetivo:** publicar un puerto del contenedor en tu máquina, servir tu propio HTML con nginx y entender las limitaciones de puertos en modo rootless.

**Tiempo:** 15 min · **Conceptos:** `-p host:contenedor`, `podman port`, `EXPOSE`, `-P`, bind mount de solo lectura, puertos < 1024

![Mapeo de puertos](../../docs/assets/diagrams/ports.svg)

## Antes de empezar

```console
$ bash exercises/04-puertos-web/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Corre nginx publicando un puerto

```console
$ podman run -d --name lab-web -p 8080:80 docker.io/library/nginx:1.29-alpine
$ curl -s localhost:8080 | grep title
<title>Welcome to nginx!</title>
```

> 💡 **Tip:** si el `curl` no devuelve nada, espera un segundo y repítelo. Pasa si copias el bloque entero con **Copiar**: el `curl` llega antes de que nginx termine de arrancar. Te ocurrirá con cualquier servidor del taller (la app, Redis, Postgres…).

`-p 8080:80` = "lo que llegue al puerto **8080 de mi máquina** mándalo al puerto **80 del contenedor**". El orden es siempre `HOST:CONTENEDOR`. Abre <http://localhost:8080> en tu navegador.

> 🐚 **Shell · `curl -s … | grep title`:** `curl` descarga la página como texto (`-s` = sin barra de progreso) y `grep title` deja solo las líneas que contienen `title`. Es la forma de "mirar" una web desde la terminal. Ver [00b, paso 3](../00b-shell/README.md).

### Paso 2 — Consulta los puertos

```console
$ podman port lab-web
80/tcp -> 0.0.0.0:8080
$ podman ps --format '{{.Names}} {{.Ports}}'
lab-web 0.0.0.0:8080->80/tcp
```

`0.0.0.0` significa que escucha en **todas** las interfaces: cualquiera en tu red puede entrar. Para que solo tú puedas: `-p 127.0.0.1:8080:80`.

### Paso 3 — Sin `-p` no hay acceso

```console
$ podman run -d --name lab-web-oculto docker.io/library/nginx:1.29-alpine
$ podman port lab-web-oculto
$ curl -s --max-time 2 localhost:80 || echo "nada escucha"
nada escucha
```

El contenedor tiene su propia red aislada. `EXPOSE 80` en la imagen es solo **documentación**; no publica nada.

> 🐚 **Shell · `||`:** `A || B` ejecuta B solo si A falla. Aquí `curl` falla porque nada escucha en el 80 (`--max-time 2` = no esperar más de 2 s), y por eso se imprime el mensaje. Ver [00b, paso 4](../00b-shell/README.md).

```console
$ podman rm -f lab-web-oculto
```

### Paso 4 — Puertos aleatorios con `-P`

```console
$ podman run -d --name lab-web-p -P docker.io/library/nginx:1.29-alpine
$ podman port lab-web-p
80/tcp -> 0.0.0.0:41237
$ podman rm -f lab-web-p
```

`-P` publica **todos** los puertos `EXPOSE` de la imagen en puertos libres al azar del host.

### Paso 5 — Puertos privilegiados en rootless

```console
$ podman run --rm -p 80:80 docker.io/library/nginx:1.29-alpine
Error: pasta failed with exit code 1:
Listen failed for HOST TCP port */80: Permission denied
```

Un usuario normal no puede abrir puertos < 1024 (límite en `/proc/sys/net/ipv4/ip_unprivileged_port_start`). Opciones: usar 8080 (lo normal en desarrollo), bajar el límite con `sudo sysctl net.ipv4.ip_unprivileged_port_start=80` (cambia la seguridad de todo el sistema) o poner un proxy delante.

> 🐳 **En Docker era…** funcionaba porque el daemon corre como **root**. Ese es justo el riesgo que Podman rootless evita.

### Paso 6 — Sirve tu propio sitio con un bind mount

Detén el nginx anterior y crea uno que sirva la carpeta `site/` de este ejercicio (recuerda: estás en la carpeta `podman/`):

```console
$ podman rm -f lab-web
$ podman run -d --name lab-web -p 8080:80 \
    -v ./exercises/04-puertos-web/site:/usr/share/nginx/html:ro,Z \
    docker.io/library/nginx:1.29-alpine
$ curl -s localhost:8080 | grep h1
<h1>🦭 ¡Hola desde un contenedor!</h1>
```

```anatomia
podman run -d --name lab-web -p 8080:80 -v ./exercises/04-puertos-web/site:/usr/share/nginx/html:ro,Z docker.io/library/nginx:1.29-alpine
-p 8080:80                         → puerto **de tu máquina** : puerto **del contenedor**
-v                                 → monta algo dentro del contenedor. Su valor tiene tres partes separadas por `:`…
./exercises/04-puertos-web/site    → …el origen: una carpeta de tu máquina (empieza por `./`, así que es una ruta y no un nombre de volumen)…
:/usr/share/nginx/html             → …el destino: dónde aparece dentro del contenedor (la carpeta que sirve nginx)…
:ro,Z                              → …y opciones: solo lectura y etiqueta de SELinux
docker.io/library/nginx:1.29-alpine → la imagen. Sin nada detrás, ejecuta el `CMD` de la imagen: arrancar nginx
```

- `-v ./exercises/04-puertos-web/site:/usr/share/nginx/html` monta tu carpeta **encima** de la del contenedor. La ruta del host empieza por `./` (relativa a donde estás); sin `./` ni `/`, Podman la interpretaría como el **nombre de un volumen** (ejercicio 05).
- `:ro` = solo lectura (nginx no necesita escribir ahí).
- `:Z` = re-etiqueta para SELinux (Fedora/RHEL). En Ubuntu no hace nada, pero es buena costumbre.

### Paso 7 — Edita en vivo

Cambia el texto del `<h1>` en `exercises/04-puertos-web/site/index.html` (con tu editor, o `nano` en la terminal) y recarga el navegador. ¡No hace falta reiniciar nada! Así se trabaja en desarrollo.

### Paso 8 — Mira los logs de acceso

```console
$ podman logs --tail 3 lab-web
fe80::6019:e3ff:fee8:b40f - - [27/Nov/2026:00:51:41 +0000] "GET / HTTP/1.1" 200 580 "-" "curl/8.18.0"
```

> 💡 **Tip:** en rootless, la IP del cliente no es la tuya real (aquí sale una IPv6 `fe80::…`) porque el tráfico pasa por `pasta`, el componente que hace la red de usuario. Es normal.

## Verifica

Deja `lab-web` corriendo con tu sitio en el puerto 8080:

```console
$ bash exercises/04-puertos-web/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Publica el mismo nginx **solo para localhost** en el puerto 9090, en un segundo contenedor `lab-web-local`.
2. ⭐ Corre dos nginx a la vez sirviendo el mismo sitio en 8081 y 8082.
3. ⭐⭐ Sirve una página de error 404 propia: crea `site/404.html` y monta la config que te damos, [`nginx-404.conf`](nginx-404.conf), **en lugar de** la de nginx (`/etc/nginx/conf.d/default.conf`). Pruébalo con `curl -s localhost:PUERTO/no-existe`. ¿Por qué no bastaba con crear el `404.html`?
4. ⭐⭐ Publica un puerto **UDP**. Como servidor usa netcat, que ya viene en Alpine: `nc -lu -p 53` escucha en el puerto 53/UDP del contenedor. Publícalo en el 5353 de tu máquina.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** El paso 2 explica cómo limitar en qué dirección escucha un puerto publicado.
- **2.** Mismo puerto **del contenedor**, distinto puerto **de tu máquina**, y nombres distintos.
- **3.** Un archivo se monta con `-v` igual que una carpeta. Compara la config por defecto (`podman exec lab-web cat /etc/nginx/conf.d/default.conf`) con `nginx-404.conf`: ¿qué línea está comentada en la de nginx?
- **4.** `-p` admite un sufijo de protocolo después del puerto del contenedor.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `-p 127.0.0.1:9090:80`.
- **2.** `-p 8081:80` en uno y `-p 8082:80` en otro, con el mismo `-v`.
- **3.** Un segundo `-v ./exercises/04-puertos-web/nginx-404.conf:/etc/nginx/conf.d/default.conf:ro,Z`. En la config por defecto, `error_page 404` está comentado (`#`).
- **4.** `podman run -d --name lab-udp -p 5353:53/udp IMAGEN nc -lu -p 53`, y compruébalo con `podman port lab-udp`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ podman rm -f lab-web lab-web-local
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `-p 8080:80` | Publicar HOST:CONTENEDOR |
| `-p 127.0.0.1:8080:80` | Solo accesible desde tu máquina |
| `-P` | Publicar todos los EXPOSE en puertos aleatorios |
| `podman port N` | Ver los puertos publicados |
| `-v ./dir:/ruta:ro,Z` | Montar una carpeta local (solo lectura, SELinux) |
