# Glosario

> Los términos del taller en una o dos frases, con un enlace al sitio donde se ven en práctica. En la guía HTML, la **primera vez** que aparece uno en cada página está subrayado con puntos: pasa el ratón por encima, tócalo o pulsa Enter sobre él para ver la definición sin salir de la página.

## Contenedores e imágenes

### OCI

*Open Container Initiative*: el estándar de formato de imágenes y de runtimes que comparten Podman, Docker y Kubernetes. Por eso una imagen construida con uno funciona en los otros. Ver [00 · Conceptos](00-conceptos.md).

### Registry

*También:* `registries`

Servidor del que se descargan (`pull`) y al que se suben (`push`) imágenes: `docker.io`, `quay.io`, `ghcr.io`… Es la primera parte del nombre completo de una imagen. Ver [03 · Imágenes](../../exercises/03-imagenes/README.md).

### Tag

*También:* `tags`

Etiqueta legible de una versión de una imagen (`3.22`, `latest`). Es **móvil**: quien publica la imagen puede apuntarla mañana a otro contenido. Ver [03, paso 2](../../exercises/03-imagenes/README.md).

### Digest

*También:* `digests`

Hash del contenido de una imagen (`sha256:…`). Es **inmutable**: si cambia un solo byte, cambia el digest. Úsalo cuando necesites la misma imagen exacta siempre. Ver [03, paso 2](../../exercises/03-imagenes/README.md).

### Capa

*También:* `capas`

Cada instrucción de un Containerfile que crea archivos (`RUN`, `COPY`, `ADD`) produce una capa; una imagen es una pila de capas de solo lectura, y las capas iguales se comparten entre imágenes. Ver [03, paso 3](../../exercises/03-imagenes/README.md).

### Containerfile

*También:* `Dockerfile`

La receta para construir una imagen, con el mismo formato que un Dockerfile (Podman acepta los dos nombres). Ver [06 · Containerfile](../../exercises/06-containerfile/README.md).

### Contexto de build

La carpeta que le pasas a `podman build`: `COPY` solo puede usar archivos de ahí, y `.containerignore` excluye lo que no debe entrar. Ver [06 · Containerfile](../../exercises/06-containerfile/README.md).

### Multi-stage

Containerfile con varios `FROM`: una etapa instala o compila, y la etapa final copia solo el resultado. Así la imagen final no lleva compiladores ni herramientas de build. Ver [06, paso 4](../../exercises/06-containerfile/README.md).

### Healthcheck

*También:* `healthcheck`, `healthy`

Comando que Podman ejecuta cada cierto tiempo dentro del contenedor para saber si está *sano*: si sale con código 0, el contenedor está `healthy`. Ver [05, paso 4](../../exercises/05-volumenes/README.md).

## Procesos

### PID 1

El primer proceso de un contenedor. Es especial: el kernel no le aplica la acción por defecto de las señales, así que si no maneja `SIGTERM`, `podman stop` espera 10 s y acaba matándolo. `--init` pone delante un mini-init que sí lo hace. Ver [02, paso 6](../../exercises/02-ciclo-de-vida/README.md).

### Señal

*También:* `señales`, `SIGTERM`, `SIGKILL`

Aviso que el sistema envía a un proceso. `SIGTERM` (15) = "termina, por favor", y el proceso puede ordenar sus cosas antes; `SIGKILL` (9) = muerte inmediata, no se puede ignorar. Ver [02, paso 6](../../exercises/02-ciclo-de-vida/README.md).

### Código de salida

*También:* `códigos de salida`, `$?`

Número con el que termina un programa: `0` = todo bien, cualquier otro = algo falló. En la shell, `$?` guarda el del último comando. Si un proceso muere por una señal, el código es 128 + la señal (`137` = SIGKILL). Ver [00b, paso 4](../../exercises/00b-shell/README.md).

### Daemon

*También:* `daemonless`

Programa que corre siempre en segundo plano. Docker necesita uno (`dockerd`, como root); Podman no: cada comando lanza el contenedor y termina, por eso se dice que es *daemonless*. Ver [00 · Conceptos](00-conceptos.md).

## Linux y rootless

### Rootless

Contenedores lanzados por un usuario normal, sin `sudo`. Si alguien escapa del contenedor, solo tiene los permisos de tu usuario, no los de root. Ver [00 · Conceptos](00-conceptos.md).

### Namespace

*También:* `namespaces`

Mecanismo del kernel que aísla lo que ve un proceso: sus PIDs, su red, sus montajes, sus usuarios, su hostname. Un contenedor es, sobre todo, un proceso normal con namespaces propios. Ver [00 · Conceptos](00-conceptos.md).

### User namespace

*También:* `user namespaces`

Namespace que traduce UIDs: dentro del contenedor eres `root` (UID 0) y fuera sigues siendo tu usuario. Es lo que hace posible el modo rootless. Ver [05, paso 7](../../exercises/05-volumenes/README.md).

### cgroup

*También:* `cgroups`, `cgroups v2`

Mecanismo del kernel que limita los recursos (CPU, memoria, número de procesos) de un grupo de procesos. Lo usan `--memory`, `--cpus` y los `limits` del YAML de Kubernetes. Ver [09, paso 4](../../exercises/09-kube-yaml/README.md).

### UID / GID

*También:* `UIDs`

Número que identifica a un usuario (UID) o a un grupo (GID). Los dueños de los archivos se guardan como números, no como nombres; `id -u` te dice el tuyo. Ver [05, paso 7](../../exercises/05-volumenes/README.md).

### subuid / subgid

*También:* `subuids`, `/etc/subuid`, `/etc/subgid`

Rango de UIDs extra que tu usuario tiene reservado (en `/etc/subuid`). Rootless los usa para los usuarios del contenedor: el UID 1 de dentro es el primer subuid de fuera. Ver [05, paso 7](../../exercises/05-volumenes/README.md).

### SELinux

Sistema de seguridad de Fedora y RHEL que etiqueta archivos y procesos. Por eso los bind mounts llevan `:Z`: re-etiqueta la carpeta para que el contenedor pueda leerla. En Ubuntu no hace nada. Ver [04, paso 6](../../exercises/04-puertos-web/README.md).

### Puerto privilegiado

*También:* `puertos privilegiados`

Puertos por debajo de 1024. Por defecto solo root puede escuchar en ellos, por eso en rootless usamos 8080 en vez de 80. Ver [04, paso 5](../../exercises/04-puertos-web/README.md).

### tmpfs

Sistema de archivos que vive en la RAM: muy rápido, y se borra al parar el contenedor. Útil para archivos temporales. Ver los retos del [05](../../exercises/05-volumenes/README.md).

## Almacenamiento

### Named volume

*También:* `named volumes`

Volumen que gestiona Podman y que se identifica por su nombre (`lab-datos`). Sobrevive al borrar el contenedor y se puede montar en varios. Ver [05 · Volúmenes](../../exercises/05-volumenes/README.md).

### Bind mount

*También:* `bind mounts`

Montar una carpeta (o un archivo) **de tu máquina** dentro del contenedor: los cambios se ven a ambos lados al instante. Ver [04, paso 6](../../exercises/04-puertos-web/README.md).

## Redes

### DNS

Sistema que traduce nombres a direcciones IP. En una red creada con `podman network create`, Podman da DNS: cada contenedor encuentra a los demás por su nombre. Ver [07 · Redes](../../exercises/07-redes/README.md).

### CIDR

*También:* `/24`

Forma de escribir una subred: `10.89.0.0/24` = las 256 direcciones de `10.89.0.0` a `10.89.0.255` (los primeros 24 bits son fijos y el resto varía). Ver [07 · Redes](../../exercises/07-redes/README.md).

### Gateway

La dirección por la que una red sale hacia fuera; suele ser la `.1` de la subred. Ver [07 · Redes](../../exercises/07-redes/README.md).

### 0.0.0.0

Escuchar en `0.0.0.0` = en **todas** las interfaces de la máquina, así que cualquiera en tu red puede conectarse. `127.0.0.1` (*localhost*) = solo desde la propia máquina. Ver [04, paso 2](../../exercises/04-puertos-web/README.md).

### pasta

Componente que da red a los contenedores rootless y reenvía a ellos los puertos publicados en tu máquina. Ver [04, paso 8](../../exercises/04-puertos-web/README.md).

### netavark

Componente de Podman que crea las redes de contenedores (puentes, IPs y DNS con `aardvark-dns`). Ver [07 · Redes](../../exercises/07-redes/README.md).

### Proxy inverso

Servidor (como nginx) que recibe las peticiones y las reenvía a otro servicio que no está expuesto directamente. Ver los retos del [10](../../exercises/10-compose/README.md).

## Pods, Kubernetes y systemd

### Pod

*También:* `pods`

Grupo de contenedores que comparten red (se hablan por `localhost`), hostname e IPC, igual que en Kubernetes. Ver [08 · Pods](../../exercises/08-pods/README.md).

### Contenedor infra

*También:* `infra`

Contenedor mínimo y dormido que crea cada pod para "sostener" los namespaces compartidos y los puertos publicados. Ver [08 · Pods](../../exercises/08-pods/README.md).

### ConfigMap

Objeto de Kubernetes con configuración (pares clave-valor) que se inyecta en los contenedores como variables de entorno o archivos. Ver [09 · Kube YAML](../../exercises/09-kube-yaml/README.md).

### PersistentVolumeClaim

*También:* `PVC`

Petición de almacenamiento persistente en Kubernetes. `podman kube play` la convierte en un named volume. Ver [09 · Kube YAML](../../exercises/09-kube-yaml/README.md).

### Quadlet

Archivos `.container`, `.kube`, `.network`… en `~/.config/containers/systemd/` que Podman convierte en servicios de systemd. Ver [11 · Quadlet](../../exercises/11-quadlet-systemd/README.md).

### Unidad

*También:* `unidades`

Cada cosa que gestiona systemd (un servicio, un timer, un montaje…), descrita en un archivo `.service`, `.timer`… Con `--user` gestionas las unidades de tu usuario, sin root. Ver [11 · Quadlet](../../exercises/11-quadlet-systemd/README.md).

### Linger

Opción (`loginctl enable-linger`) que mantiene tus servicios de usuario corriendo aunque no tengas sesión abierta, y los arranca al encender la máquina. Ver [11, paso 6](../../exercises/11-quadlet-systemd/README.md).

## Herramientas que usa el taller

### Redis

Base de datos clave-valor que vive en memoria y es muy rápida. La app del taller la usa para contar visitas. Ver [07 · Redes](../../exercises/07-redes/README.md).

### nginx

Servidor web ligero. En el taller sirve HTML estático y, en los retos, hace de proxy inverso. Ver [04 · Puertos](../../exercises/04-puertos-web/README.md).

### Flask

Framework web mínimo de Python: la app del taller (`app.py`) está escrita con él. Ver [06 · Containerfile](../../exercises/06-containerfile/README.md).

### gunicorn

Servidor que ejecuta apps web de Python en producción (Flask solo trae uno para desarrollo). Ver [06 · Containerfile](../../exercises/06-containerfile/README.md).

### virtualenv

*También:* `venv`, `/venv`

Carpeta aislada con un Python y sus paquetes, separada de los del sistema. En el 06 se crea en la etapa de build y se copia entera (`/venv`) a la imagen final. Ver [06, paso 4](../../exercises/06-containerfile/README.md).

### YAML

Formato de texto para configuración basado en la **indentación** (con espacios, nunca tabuladores): `-` marca un elemento de lista y `---` separa documentos. Ver [09 · Kube YAML](../../exercises/09-kube-yaml/README.md).

## Shell

### Tubería

*También:* `tuberías`

`A | B`: la salida de A se convierte en la entrada de B. Ver [00b, paso 3](../../exercises/00b-shell/README.md).

### Variable de entorno

*También:* `variables de entorno`

Valor con nombre que un programa recibe al arrancar (`HOME`, `PATH`…). Los contenedores no ven las de tu shell: se las pasas con `-e`. Ver [00b, paso 5](../../exercises/00b-shell/README.md).
