# Guía del facilitador

> Para quien imparte el taller: preparación, tiempos y errores típicos.

## Preparación

- **Espacio:** las dos bases de datos ocupan **5.9 GB** en el volumen `sc-cache` (Trivy 1.9 GB, Grype 3.6 GB; medido en diciembre de 2026), más ~200 MB de la imagen de Trivy, ~100 MB de la de Grype y ~180 MB de la imagen mala. Pide **8 GB libres**.
- **Descarga:** la base de Trivy son ~150 MB comprimidos (6 s con buena red); la de Grype tarda ~50 s.
- **Imágenes:** que cada quien las descargue en casa y prepare las bases. Con eso, el resto del taller funciona **sin red** (salvo el build de la imagen mala, que baja paquetes de PyPI):

```console
$ podman pull docker.io/aquasec/trivy:0.77.0
$ podman pull docker.io/anchore/grype:v0.122.1
$ podman pull docker.io/library/python:3.11.4-slim-bookworm
$ podman run --rm -v sc-cache:/root/.cache docker.io/aquasec/trivy:0.77.0 image --download-db-only --no-progress
$ podman run --rm -v sc-cache:/.cache docker.io/anchore/grype:v0.122.1 db update
```

- **Sala sin internet:** prepara el volumen en una máquina y repártelo con `podman volume export sc-cache -o sc-cache.tar` / `podman volume create sc-cache && podman volume import sc-cache sc-cache.tar`. La función `grype` ya acepta bases de más de 5 días.
- **Las cifras cambian:** las salidas de la guía son de diciembre de 2026. Avisa al empezar que los números de cada quien serán otros; lo que importa es el orden de magnitud y qué paquetes dominan.
- Prueba antes: `python3 scripts/test-workshop.py --yes`.

## Tiempos

| Ejercicio | Tiempo |
|---|---|
| 00 | 15 min de lectura |
| 01 | 35 min |
| 02 | 40 min |

## Dónde se atasca la gente

- **01, paso 4:** la tabla de 45 000 líneas en la terminal. Por eso va a un archivo.
- **01, paso 9:** «¿cuál escáner tiene razón?». Ninguno: se fija uno para la puerta y el otro contrasta.
- **02, paso 2:** la tentación de suprimir `linux-libc-dev` con miles de excepciones. La respuesta correcta es quitar el paquete (03).
- **02, pasos 5 y 6:** fechas de caducidad en el pasado (Trivy ignora la excepción sin avisar) y `justification` con un valor que no es de los cinco.
