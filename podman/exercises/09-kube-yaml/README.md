# 09 · Kube YAML: de Podman a Kubernetes (y de vuelta)

> **Objetivo:** exportar el pod del ejercicio 08 como YAML de Kubernetes, entenderlo, y levantar un stack completo **desde YAML** con `podman kube play` — el mismo archivo que podrías aplicar en un clúster real con `kubectl`.

**Tiempo:** 25 min · **Conceptos:** `kube generate`, `kube play`, `kube down`, `--replace`, Pod, ConfigMap, PersistentVolumeClaim, `hostPort`

**Requisito:** el pod `lab-pod` del ejercicio 08 corriendo (si lo borraste, repite sus pasos 1–2).

![Podman ↔ Kubernetes](../../docs/assets/diagrams/kube.svg)

## Antes de empezar

```console
$ bash exercises/09-kube-yaml/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Genera YAML desde un pod que ya existe

```console
$ podman kube generate lab-pod -f /tmp/lab-pod.yaml
$ cat /tmp/lab-pod.yaml
```

```anatomia
podman kube generate lab-pod -f /tmp/lab-pod.yaml
podman kube generate → escribe el YAML de Kubernetes equivalente a algo que ya corre
lab-pod → qué traducir: un pod (o un contenedor, o un volumen) por su nombre
-f /tmp/lab-pod.yaml → a qué archivo escribirlo; sin `-f`, lo imprime en pantalla
```

```yaml
# Created with podman-5.7.0
apiVersion: v1
kind: Pod
metadata:
  labels:
    app: lab-pod
  name: lab-pod
spec:
  containers:
  - args:
    - redis-server
    image: docker.io/library/redis:8-alpine
    name: lab-pod-redis
    ports:
    - containerPort: 5000
      hostPort: 5000
  - env:
    - name: REDIS_HOST
      value: 127.0.0.1
    image: localhost/lab-app:1.0
    name: lab-pod-app
```

Podman tradujo lo que hiciste con comandos a un manifiesto declarativo:

| Lo que hiciste | En el YAML |
|---|---|
| `pod create --name lab-pod` | `kind: Pod`, `metadata.name` |
| `-p 5000:5000` (en el pod) | `ports: hostPort/containerPort` |
| `run --pod ... redis` | un elemento de `containers:` |
| `-e REDIS_HOST=127.0.0.1` | `env:` |

> 💡 **Tip:** el puerto aparece en el contenedor de Redis porque el pod lo publica para **todos**; en Kubernetes da igual en qué contenedor lo declares: comparten red.

Prueba también `podman kube generate --service lab-pod` — añade un `kind: Service` (tipo NodePort) para exponerlo en un clúster.

### Paso 2 — Libera el puerto: borra el pod original

```console
$ podman pod rm -f lab-pod
```

### Paso 3 — Recrea el pod desde el YAML generado

```console
$ podman kube play /tmp/lab-pod.yaml
Pod:
6725dbb64cda...
Containers:
6263db3eba22...
d7f5edef9ddc...
$ curl -s localhost:5000 | grep Visitas
<p>Visitas: <b>1</b></p>
```

Un solo comando recreó el pod con sus dos contenedores. Esto es **infraestructura como código**. El contador volvió a 1 porque Redis no tenía volumen: lo arreglamos en el siguiente paso.

```console
$ podman kube down /tmp/lab-pod.yaml
```

### Paso 4 — Un YAML más completo, escrito a mano

> 💡 **YAML en 30 segundos:** `clave: valor`; la **indentación** (con espacios, nunca tabuladores) indica qué va dentro de qué; `- ` empieza un elemento de una lista; `---` separa varios documentos en un mismo archivo; `#` es un comentario. Casi todos los errores de `kube play` son de indentación.

Abre [`lab-kube.yaml`](lab-kube.yaml). Tiene **tres** documentos separados por `---`:

1. **ConfigMap** `lab-kube-config`: configuración (`APP_COLOR`, `REDIS_HOST`) que el contenedor carga con `envFrom`.
2. **PersistentVolumeClaim** `lab-kube-redis-data`: Podman lo convierte en un **named volume**.
3. **Pod** `lab-kube`: Redis con `--appendonly yes` guardando en el volumen, y la app publicada en el puerto **5050** con un límite de 256 MiB de RAM.

### Paso 5 — Levántalo

```console
$ podman kube play exercises/09-kube-yaml/lab-kube.yaml
Volumes:
lab-kube-redis-data
Pod:
6725dbb64cda...
Containers:
...
$ podman pod ps
POD ID        NAME      STATUS   CREATED        INFRA ID      # OF CONTAINERS
6725dbb64cda  lab-kube  Running  3 seconds ago  5c1b96c91f90  3
$ podman ps --filter pod=lab-kube --format '{{.Names}}'
742a96da8a10-infra
lab-kube-redis
lab-kube-app
$ curl -s localhost:5050 | grep -o 'Visitas: <b>[0-9]*'
Visitas: <b>1
```

Fíjate en los nombres: `<pod>-<contenedor>` (el infra usa el ID del pod). Abre <http://localhost:5050>: el fondo es verde azulado (`APP_COLOR` del ConfigMap).

```console
$ podman inspect -f '{{.HostConfig.Memory}}' lab-kube-app
268435456
```

256 MiB = 268435456 bytes: el `resources.limits.memory` se aplicó.

### Paso 6 — Persistencia con `kube down` / `kube play`

```console
$ podman kube down exercises/09-kube-yaml/lab-kube.yaml
$ podman volume ls
DRIVER      VOLUME NAME
local       lab-kube-redis-data
$ podman kube play exercises/09-kube-yaml/lab-kube.yaml
$ curl -s localhost:5050 | grep -o 'Visitas: <b>[0-9]*'
Visitas: <b>2
```

`kube down` borra pods y contenedores pero **conserva los volúmenes** (para borrarlos también: `kube down --force`).

### Paso 7 — Cambia algo y aplica con `--replace`

Edita `lab-kube.yaml` y cambia `APP_COLOR` a `"#be123c"`. Luego:

```console
$ podman kube play --replace exercises/09-kube-yaml/lab-kube.yaml
$ curl -s localhost:5050 | grep -o 'background:[^;]*'
background:#be123c
```

`--replace` = `down` + `play`. Es lo más parecido a `kubectl apply`.

> ⚠️ **Cuidado:** Podman implementa un **subconjunto** de Kubernetes: Pod, Deployment (1 réplica), DaemonSet, Job, ConfigMap, Secret, PVC… No hay scheduler, ni varias réplicas reales, ni `Ingress`. Es para desarrollo local y para servidores sencillos (ver ejercicio 11 con Quadlet `.kube`).

## Verifica

Deja `lab-kube` corriendo:

```console
$ bash exercises/09-kube-yaml/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐⭐⭐ Convierte el `kind: Pod` en un `kind: Deployment` (con `replicas: 1` y `template:`) y levántalo. ¿Cómo se llama ahora el pod?
2. ⭐⭐⭐ Añade un **Secret** con una contraseña para Redis (`requirepass`) y pásala a la app, que la lee de la variable `REDIS_PASSWORD`. (Si construiste `lab-app:1.0` con una versión anterior del taller, reconstrúyela: ejercicio 06, paso 5.)
3. ⭐ Genera un YAML que incluya **también el volumen** a partir de un contenedor suelto: `podman run -d --name lab-solo -v lab-vol:/data docker.io/library/redis:8-alpine` y luego `podman kube generate lab-solo`.
4. ⭐⭐⭐ Si tienes un clúster (kind, minikube, k3s), aplica `lab-kube.yaml` con `kubectl apply -f`. ¿Qué tendrías que cambiar?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Un Deployment **envuelve** al pod: lo que hoy está en `metadata` y `spec` del pod pasa a `spec.template`, y hace falta un `selector`. Busca "Deployment" en la documentación de Kubernetes. Cuidado con la indentación: todo el pod se mueve dos niveles a la derecha.
- **2.** Son tres piezas: un documento `kind: Secret` (separado con `---`), `env` con `valueFrom.secretKeyRef` en los contenedores, y Redis arrancado con `--requirepass`. `podman kube play` entiende `kind: Secret`.
- **3.** Es literal; fíjate en qué `kind:` nuevo aparece en la salida.
- **4.** ¿De dónde sacaría el clúster la imagen `localhost/lab-app:1.0`? ¿Y qué pasa con `hostPort` si hay varias máquinas?

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `apiVersion: apps/v1`, `kind: Deployment`, `spec.replicas: 1` y `spec.selector.matchLabels` igual a las `labels` de `spec.template.metadata`. El pod se llamará `lab-kube-pod`.
- **2.** En el Secret, `stringData: {password: s3creta}`. En Redis, `args: ["sh", "-c", "exec redis-server --appendonly yes --requirepass \"$REDIS_PASSWORD\""]`. Compruébalo con `podman exec lab-kube-redis redis-cli ping`: debe responder `NOAUTH`.
- **3.** Aparece un `PersistentVolumeClaim` llamado `lab-vol`. Limpia con `podman rm -f lab-solo && podman volume rm lab-vol`.
- **4.** Subir la imagen a un registry (`podman push`), cambiar `hostPort` por un `Service` y tener una StorageClass para el PVC.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ podman kube down --force exercises/09-kube-yaml/lab-kube.yaml
$ rm -f /tmp/lab-pod.yaml
```

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `podman kube generate POD [-f f.yaml] [--service]` | Pod/contenedor → YAML |
| `podman kube play f.yaml` | YAML → pods, contenedores, volúmenes |
| `podman kube play --replace f.yaml` | Re-aplicar cambios |
| `podman kube down [--force] f.yaml` | Bajar (y con `--force` borrar volúmenes) |
