# 11 · Quadlet: contenedores como servicios de systemd

> **Objetivo:** que tus contenedores arranquen solos al encender la máquina y se reinicien si fallan — sin daemon — describiéndolos en archivos **Quadlet** que systemd convierte en servicios.

**Tiempo:** 30 min · **Conceptos:** Quadlet (`.container`, `.kube`, `.volume`, `.network`), `systemctl --user`, `daemon-reload`, `journalctl`, `loginctl enable-linger`, `podman auto-update`

![Quadlet → systemd](../../docs/assets/diagrams/quadlet.svg)

## ¿Por qué?

Podman **no tiene daemon** que vigile contenedores. ¿Quién los relanza tras un reinicio? **systemd**, el gestor de servicios de Linux, que ya está ahí y es muy bueno en eso.

**Quadlet** es un *generador* de systemd: escribes un archivo corto y declarativo (`lab-web.container`) y, al hacer `daemon-reload`, Quadlet genera un `lab-web.service` completo con el `podman run` correcto.

| Archivo | Genera | Equivale a |
|---|---|---|
| `X.container` | `X.service` | `podman run` |
| `X.pod` | `X-pod.service` | `podman pod create` |
| `X.kube` | `X.service` | `podman kube play` |
| `X.volume` | `X-volume.service` | `podman volume create` |
| `X.network` | `X-network.service` | `podman network create` |
| `X.build` | `X-build.service` | `podman build` |

Rutas (modo usuario): `~/.config/containers/systemd/`. (Para root: `/etc/containers/systemd/`.)

> 🐳 **En Docker era…** `restart: always` y el daemon `dockerd` relanzando todo. Antes Podman usaba `podman generate systemd`, hoy **obsoleto**: Quadlet es la forma recomendada.

## Antes de empezar

```console
$ bash exercises/11-quadlet-systemd/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Lee el archivo Quadlet

[`quadlet/lab-web.container`](quadlet/lab-web.container):

```ini
[Unit]
Description=lab · nginx gestionado por systemd
After=network-online.target

[Container]
ContainerName=lab-web
Image=docker.io/library/nginx:1.29-alpine
PublishPort=8080:80
Volume=lab-web-html:/usr/share/nginx/html:Z
Label=lab=podman-lab
AutoUpdate=registry

[Service]
Restart=always
TimeoutStartSec=120

[Install]
WantedBy=default.target
```

`[Unit]`, `[Service]` e `[Install]` son secciones normales de systemd. `[Container]` es la de Quadlet: cada clave equivale a una opción de `podman run`.

### Paso 2 — Instálalo

Asegúrate de que nada use el puerto 8080:

```console
$ podman ps --format '{{.Names}} {{.Ports}}' | grep 8080 || echo 'nada en el 8080'   # ¿algún contenedor?
$ ss -ltn 'sport = :8080'                                    # ¿cualquier programa?
```

Si aparece `lab-web` del ejercicio 04, bórralo con `podman rm -f lab-web`. Luego instala el Quadlet:

```console
$ mkdir -p ~/.config/containers/systemd
$ cp exercises/11-quadlet-systemd/quadlet/lab-web.container ~/.config/containers/systemd/
$ systemctl --user daemon-reload
```

> 🐚 **Shell · `ss`, `~`, `mkdir -p` y `cp`:** `ss -ltn` lista los puertos en escucha (`-l`) TCP (`-t`) en números (`-n`); si solo sale la cabecera, está libre. `~` es tu carpeta personal (igual que `$HOME`). `mkdir -p` crea la ruta completa, carpetas intermedias incluidas, y no falla si ya existe. `cp ORIGEN DESTINO/` copia el archivo dentro de la carpeta; con varios orígenes (paso 7), el último argumento es siempre el destino.

### Paso 3 — Mira lo que generó Quadlet

```console
$ /usr/libexec/podman/quadlet -dryrun -user
---lab-web.service---
...
[Service]
Restart=always
KillMode=mixed
ExecStop=/usr/bin/podman rm -v -f -i lab-web
Type=notify
ExecStart=/usr/bin/podman run --name lab-web --replace --rm --cgroups=split --sdnotify=conmon -d -v lab-web-html:/usr/share/nginx/html:Z --label io.containers.autoupdate=registry --publish 8080:80 --label lab=podman-lab docker.io/library/nginx:1.29-alpine
```

¡Todo eso te ahorraste! También: `systemctl --user cat lab-web.service`.

La ruta `/usr/libexec/podman/quadlet` es la de Ubuntu, Debian y Fedora; en Arch es `/usr/lib/podman/quadlet`. Una forma que funciona en cualquier distro:

```console
$ systemd-analyze --user --generators=true verify lab-web.service
```

```anatomia
systemd-analyze --user --generators=true verify lab-web.service
systemd-analyze → la navaja de diagnóstico de systemd
--user → trabaja con las unidades de **tu** usuario, no las del sistema (sin `sudo`)
--generators=true → ejecuta antes los *generadores*, como el de Quadlet, que convierte tu `.container` en el `.service`
verify → revisa la unidad sin arrancarla y muestra sus errores
lab-web.service → la unidad que se genera a partir de `lab-web.container`
```

> 💡 **Tip:** si un `.container` tiene un error, el servicio simplemente **no aparece**. Usa `-dryrun` (o `systemd-analyze … verify`) para ver el mensaje del generador.

### Paso 4 — Arráncalo

```console
$ systemctl --user start lab-web.service
$ systemctl --user status lab-web.service
● lab-web.service - lab · nginx gestionado por systemd
     Loaded: loaded (/home/tu/.config/containers/systemd/lab-web.container; generated)
     Active: active (running) since ...
     CGroup: /user.slice/user-1000.slice/user@1000.service/app.slice/lab-web.service
             ├─libpod-payload-b582fb3b...
             │ ├─103572 "nginx: master process nginx -g daemon off;"
$ curl -s localhost:8080 | grep title
<title>Welcome to nginx!</title>
$ podman ps --format '{{.Names}} {{.Status}}'
lab-web Up 5 seconds
```

Es un contenedor normal: `podman ps`, `logs`, `exec` funcionan igual.

### Paso 5 — systemd lo vigila

Mata el contenedor y observa cómo systemd lo resucita:

```console
$ podman kill lab-web
$ sleep 3
$ podman ps --format '{{.Names}} {{.Status}}'
lab-web Up 2 seconds
```

Los logs van al **journal**:

```console
$ journalctl --user -u lab-web.service -n 5
Nov 26 19:00:29 lab lab-web[103738]: ... [notice] 1#1: start worker process 46
$ journalctl --user -u lab-web.service -f      # en vivo (Ctrl-C para salir)
```

```anatomia
journalctl --user -u lab-web.service -n 5
journalctl → lee el *journal*, donde systemd guarda los logs de todos los servicios
--user → el journal de tu usuario
-u lab-web.service → solo los mensajes de esta unidad (*unit*)
-n 5 → las últimas 5 líneas. Con `-f` las sigue en vivo, como `podman logs -f`
```

### Paso 6 — Arranque automático y *linger*

No hace falta `systemctl enable` (de hecho falla: *"Unit ... is transient or generated"*). La sección `[Install] WantedBy=default.target` hace que arranque **al iniciar tu sesión**.

Para que arranque **al encender la máquina aunque no inicies sesión**:

```console
$ loginctl enable-linger $USER
$ loginctl show-user $USER -p Linger
Linger=yes
```

> 🐚 **Shell · `$USER`:** tu shell lo sustituye por tu nombre de usuario antes de ejecutar el comando, así que el mismo texto funciona para todos. Compruébalo con `echo $USER`.

> ⚠️ **Cuidado:** con *linger*, tus servicios de usuario corren siempre. Desactívalo con `loginctl disable-linger $USER` cuando termines el lab si no lo necesitas.

### Paso 7 — Un stack entero con `.kube`

Reutiliza el YAML del ejercicio 09:

```console
$ cp exercises/09-kube-yaml/lab-kube.yaml exercises/11-quadlet-systemd/quadlet/lab-kube.kube ~/.config/containers/systemd/
$ systemctl --user daemon-reload
$ systemctl --user start lab-kube.service
$ podman pod ps --format '{{.Name}} {{.Status}}'
lab-kube Running
$ curl -s localhost:5050 | grep -o 'Visitas: <b>[0-9]*'
Visitas: <b>1
```

[`lab-kube.kube`](quadlet/lab-kube.kube) solo dice `Yaml=%h/.config/containers/systemd/lab-kube.yaml` (`%h` = tu home). Así despliegas en un servidor el **mismo** YAML que usas en Kubernetes.

### Paso 8 — Actualizaciones automáticas

`AutoUpdate=registry` marca el contenedor para `podman auto-update`:

```console
$ podman auto-update --dry-run
UNIT             CONTAINER               IMAGE                                POLICY    UPDATED
lab-web.service  2fc3983fbe58 (lab-web)  docker.io/library/nginx:1.29-alpine  registry  false
```

Si el tag en el registry apunta a una imagen nueva, `podman auto-update` la descarga y reinicia el servicio (y si falla, hace *rollback*). Puedes programarlo: `systemctl --user enable --now podman-auto-update.timer`.

### Paso 9 — Modifica y recarga

Cambia `PublishPort=8080:80` por `PublishPort=8081:80` en `~/.config/containers/systemd/lab-web.container` y:

```console
$ systemctl --user daemon-reload
$ systemctl --user restart lab-web.service
$ curl -s localhost:8081 | grep title
```

Regla de oro: **editas el archivo → `daemon-reload` → `restart`**.

## Verifica

Con `lab-web.service` y `lab-kube.service` activos:

```console
$ bash exercises/11-quadlet-systemd/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐⭐ Crea un `lab-web-html.volume` y haz que `lab-web.container` lo use como `Volume=lab-web-html.volume:/usr/share/nginx/html`. ¿Qué servicio nuevo aparece?
2. ⭐⭐⭐ Crea un `lab-red.network` y dos `.container` (app + redis) que lo usen: el stack del ejercicio 07, pero como servicios.
3. ⭐⭐ Haz que `lab-app` (ej. 06) espere a Redis con `Requires=` y `After=` en `[Unit]`.
4. ⭐⭐⭐ Añade `HealthCmd=` y `Notify=healthy` a un `.container`. ¿Qué cambia en cuándo systemd considera el servicio "activo"?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Un `.volume` mínimo solo necesita la sección `[Volume]`, y puede estar vacía. Tras `daemon-reload`, mira `systemctl --user list-units 'lab-*'`.
- **2.** Un `.network` es como un `.volume`, con sección `[Network]`. En cada `.container`, `Network=lab-red.network`. ¿Cómo debe llamarse el contenedor de Redis para que la app lo encuentre por DNS?
- **3.** `Requires=X` = "si X no arranca, yo tampoco"; `After=X` = "arráncame después de X". Nombran **servicios** (`.service`), no archivos.
- **4.** `man podman-systemd.unit` y busca `Notify` (con `/`). Mide con `time systemctl --user start …`, con y sin `Notify=healthy`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** Con eso basta: aparece `lab-web-html-volume.service`, y `lab-web.service` pasa a depender de él.
- **2.** `ContainerName=lab-redis` en el de Redis y `Environment=REDIS_HOST=lab-redis` en el de la app. Tienes archivos de ejemplo en `solution/`.
- **3.** En `lab-app.container`, sección `[Unit]`: `Requires=lab-redis.service` y `After=lab-redis.service`.
- **4.** En `[Container]`: `HealthCmd=redis-cli ping` y `Notify=healthy`. El `start` espera al primer healthcheck sano, no solo a que el proceso arranque.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ systemctl --user stop lab-web.service lab-kube.service
$ rm ~/.config/containers/systemd/lab-*
$ systemctl --user daemon-reload
$ podman volume rm lab-web-html lab-kube-redis-data
$ loginctl disable-linger $USER     # si lo activaste y no lo quieres
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `~/.config/containers/systemd/*.container` | Dónde van los Quadlet de usuario |
| `systemctl --user daemon-reload` | Regenerar servicios tras editar |
| `systemctl --user start/stop/restart/status X.service` | Controlar |
| `journalctl --user -u X.service [-f]` | Logs |
| `/usr/libexec/podman/quadlet -dryrun -user` | Depurar el generador |
| `loginctl enable-linger $USER` | Servicios sin sesión iniciada |
| `podman auto-update [--dry-run]` | Actualizar imágenes |
