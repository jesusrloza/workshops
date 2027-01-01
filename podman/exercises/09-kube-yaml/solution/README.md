# Soluciones · 09

**1. Deployment** — sustituye el documento `kind: Pod` por:
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: lab-kube
spec:
  replicas: 1
  selector:
    matchLabels: {app: lab-kube}
  template:
    metadata:
      labels: {app: lab-kube}
    spec:
      containers: [ ...los mismos contenedores... ]
      volumes:    [ ...el mismo volumen... ]
```
El pod se llamará `lab-kube-pod` (Podman añade `-pod` al nombre del Deployment).

**2. Secret**
```yaml
apiVersion: v1
kind: Secret
metadata:
  name: lab-kube-secret
stringData:
  password: s3creta
```
```yaml
    - name: redis
      args: ["sh", "-c", "exec redis-server --appendonly yes --requirepass \"$REDIS_PASSWORD\""]
      env:
        - name: REDIS_PASSWORD
          valueFrom:
            secretKeyRef: {name: lab-kube-secret, key: password}
    - name: app
      # ...lo mismo que antes, más:
      env:
        - name: REDIS_PASSWORD
          valueFrom:
            secretKeyRef: {name: lab-kube-secret, key: password}
```
```console
$ podman kube play --replace exercises/09-kube-yaml/lab-kube.yaml
$ curl -s localhost:5050 | grep -o 'Visitas: <b>[0-9]*'
Visitas: <b>1
$ podman exec lab-kube-redis redis-cli ping
NOAUTH Authentication required.
$ podman exec lab-kube-redis redis-cli -a s3creta --no-auth-warning ping
PONG
```
- `stringData` acepta texto plano; en `data` habría que codificarlo en base64 (`echo -n s3creta | base64`).
- Redis se arranca con `sh -c` para que `$REDIS_PASSWORD` lo expanda la shell **del contenedor** (por eso las comillas escapadas).
- El volumen guarda los datos de la versión sin contraseña; si el contador "salta", es que lo conservaste.

**3.**
```console
$ podman run -d --name lab-solo -v lab-vol:/data docker.io/library/redis:8-alpine
$ podman kube generate lab-solo
```
Verás un `PersistentVolumeClaim` llamado `lab-vol` y su `volumeMounts`. Limpia con `podman rm -f lab-solo && podman volume rm lab-vol`.

**4.** Cambios para un clúster real:
- Subir la imagen a un registry (`podman push localhost/lab-app:1.0 quay.io/TU_USUARIO/lab-app:1.0`) y usar ese nombre.
- `hostPort` es mala práctica en clústeres: usa un `Service` (`podman kube generate --service`).
- El PVC necesita una StorageClass disponible en el clúster.
