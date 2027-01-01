# Solución · 12

```console
$ cd exercises/12-reto-final
$ cp solution/Containerfile solution/lab-final.yaml .
$ podman build -t localhost/lab-final-app:1.0 .
$ sed "s#%h/ruta/a/podman#$(cd ../.. && pwd)#" solution/lab-final.kube > ~/.config/containers/systemd/lab-final.kube
$ systemctl --user daemon-reload
$ systemctl --user start lab-final.service
$ curl -s localhost:5080 | grep Visitas
$ bash check.sh
$ cd ../..
```

El `sed` sustituye la ruta de ejemplo por la real: `$(cd ../.. && pwd)` es la ruta absoluta de la carpeta `podman/`.

¿Por qué sobreviven las visitas? Redis escribe cada operación en `/data/appendonly.aof` (`--appendonly yes`), y `/data` es el volumen `lab-final-data`, que **no** se borra cuando systemd para el servicio (`kube down` sin `--force`).
