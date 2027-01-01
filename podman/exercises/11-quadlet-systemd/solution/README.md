# Soluciones · 11

Los archivos de ejemplo están en esta carpeta: [`lab-web-html.volume`](lab-web-html.volume), [`lab-red.network`](lab-red.network), [`lab-redis.container`](lab-redis.container), [`lab-app.container`](lab-app.container).

**1.** Con `Volume=lab-web-html.volume:/usr/share/nginx/html` (fíjate en el `.volume`), Quadlet crea `lab-web-html-volume.service` y hace que `lab-web.service` dependa de él. El volumen se llamará `systemd-lab-web-html` salvo que pongas `VolumeName=` en el `.volume`.

**2 y 3.**
```console
$ cp exercises/11-quadlet-systemd/solution/lab-{red.network,redis.container,app.container} ~/.config/containers/systemd/
$ systemctl --user daemon-reload
$ systemctl --user start lab-app.service      # arranca también red y redis por las dependencias
$ curl -s localhost:5000 | grep Visitas
```

**4.** Con `Notify=healthy`, systemd no marca el servicio como *active* hasta que el healthcheck pase por primera vez. Así, los servicios que dependen de él (`After=`) esperan a que esté **listo**, no solo arrancado.
