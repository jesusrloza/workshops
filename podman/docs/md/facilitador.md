# Guía del facilitador

> Para quien imparte el taller: cómo prepararlo, cómo repartir el tiempo, dónde se atasca la gente y qué contestar. La columna **Real** y las notas de cada edición se rellenan después de impartirlo. Es lo más valioso de esta página: apúntalo mientras la sesión está fresca.

## Antes de la sesión

### Una semana antes

- Envía los requisitos del [README](../../README.md#requisitos) y pide que ejecuten `bash scripts/doctor.sh` y te manden lo que salga en rojo.
- Pregunta quién usa **macOS o Windows**: el taller asume Linux (ver [Si alguien no tiene Linux](#si-alguien-no-tiene-linux)).
- Prueba el taller entero en una máquina limpia (una VM recién instalada, con la misma distro que el público). Detecta si una versión nueva de Podman o de una imagen cambió una salida o rompió un paso:

```console
$ python3 scripts/test-workshop.py --yes --report /tmp/informe-taller.md
```

Para ver antes qué va a ejecutar, sin ejecutar nada: `python3 scripts/test-workshop.py --dry-run`.

### El día antes

- Pide a los asistentes que **descarguen las imágenes en casa**: el wifi de una sala con 20 personas haciendo `pull` a la vez es el cuello de botella más común.

```console
$ for img in alpine:3.22 nginx:1.29-alpine postgres:17-alpine python:3.13-alpine redis:8-alpine; do podman pull docker.io/library/$img; done
```

- El ejercicio 06 descarga paquetes de PyPI al construir la imagen: hace falta internet también durante la sesión.
- Si cambiaste algún Markdown, regenera la guía: `python3 scripts/build-docs.py`.

### Al empezar

- `doctor.sh` en verde en todas las máquinas. Lo que falle aquí se arrastra todo el día.
- Explica las convenciones del [README](../../README.md#convenciones-del-lab) en 2 minutos: se trabaja desde `podman/`, todo lleva el prefijo `lab-`, cada ejercicio empieza con `check.sh --pre` y termina con `check.sh`, y los retos tienen dificultad y dos pistas antes de la solución.

## Agenda en tres sesiones

Sumando los tiempos de cada módulo, el taller dura **5–6 h**. Mejor en tres sesiones:

| Sesión | Módulos | Estimado | Si falta tiempo |
|---|---|---|---|
| 1 · Fundamentos | 00, 00b, 01–05 | 2 h 05 min + pausa | 00b como tarea previa para quien ya sabe bash; 03 pasos 7–9 opcionales |
| 2 · Construir y conectar | 06–09 | 1 h 35 min | Los retos del 09 |
| 3 · Operar | 10–12 | 1 h 35 min – 2 h 20 min | 10 es opcional (repite 08–09 con otra herramienta); el 12 puede quedar como tarea con su `check.sh` |

Dependencias entre ejercicios que conviene recordar:

- El **06** construye `localhost/lab-app:1.0`, que usan del 07 al 12. Quien se salte el 06 puede construirla en un comando: `podman build -t localhost/lab-app:1.0 exercises/06-containerfile/app`.
- El paso 1 del **09** parte del pod `lab-pod` del **08**: no lo limpies antes.
- Los ejercicios **06, 07, 08 y 10** usan el puerto **5000**: hay que limpiar uno antes de empezar el siguiente (`check.sh --pre` lo detecta).

## Por módulo

| Módulo | Estimado | Real | Dónde se atasca la gente | Qué hacer |
|---|---|---|---|---|
| 00 · Conceptos | 10 min | | — | Leerlo juntos; no más de 10 min |
| 00b · Shell | 20 min | | Comillas simples vs dobles (el reloj "congelado") | Dejar que fallen: `check.sh` detecta el reloj congelado y explica por qué |
| 01 · Alpine | 15 min | | **Ctrl-P Ctrl-Q** no funciona en la terminal de VS Code (Ctrl-P abre el buscador de archivos); la "otra terminal" del paso 5 | Usar una terminal normal, o `--detach-keys ctrl-x,ctrl-x` |
| 02 · Ciclo de vida | 20 min | | `podman stop` tarda 10 s y parece colgado; las plantillas `--format` | Es a propósito (PID 1, paso 6); el cheat sheet tiene una guía de `--format` |
| 03 · Imágenes | 20 min | | `image prune` pregunta y alguno se queda esperando; el `.tar` de `/tmp` desaparece si reinician | Responder `y`; repetir el `save` |
| 04 · Puertos | 15 min | | Puerto 8080 ocupado; el error del puerto 80 parece un fallo; `curl` justo tras arrancar no devuelve nada | `--pre` dice quién ocupa el puerto; el error del 80 es la lección; repetir el `curl` |
| 05 · Volúmenes | 25 min | | Pasos 6–8: UIDs y permisos, sobre todo si el UID no es 1000 | El paso 6 enseña a calcular los números propios; dibujar el mapeo en la pizarra |
| 06 · Containerfile | 30 min | | Olvidar el `cd` (o no volver); build lento por PyPI | El ejercicio avisa del `cd`; `pwd` cuando alguien se pierda |
| 07 · Redes | 20 min | | Puerto 5000 aún en uso por el 06; aviso `rootless netns … permission denied` al borrar | `--pre`; el aviso es inofensivo ([troubleshooting](troubleshooting.md)) |
| 08 · Pods | 20 min | | Puerto 5000 del 07; el 8090 del paso 7 puede estar ocupado por otro programa | `--pre` lo detecta; cambiar a otro puerto libre |
| 09 · Kube YAML | 25 min | | Indentación del YAML; limpiar el 08 antes de tiempo | Copiar y pegar el YAML entero; el 09 necesita `lab-pod` |
| 10 · Compose | 20 min | | `podman-compose` sin instalar; el `cd` | `doctor.sh` lo avisa antes |
| 11 · Quadlet | 30 min | | No hay sesión de systemd de usuario (entraron con `su` o por SSH raro); *linger* | `--pre` comprueba `systemctl --user`; entrar con un login normal |
| 12 · Reto final | 45–90 min | | Tiempo | Ir por los 4 bloques del `check.sh` en orden; las pistas están en el enunciado |

## Herramientas

| Comando | Para qué |
|---|---|
| `bash scripts/doctor.sh` | ¿La máquina está lista para el taller? |
| `bash exercises/NN-*/check.sh --pre` | ¿Puedo empezar este ejercicio? Dice qué estorba y cómo quitarlo |
| `bash exercises/NN-*/check.sh` | ¿Terminé el ejercicio? |
| `bash scripts/cleanup.sh -y` | Borrar todo lo del lab (`lab-*`) para empezar de cero |
| `python3 scripts/test-workshop.py` | Ejecutar el taller entero de forma automática (en una VM) |

Para rescatar a alguien muy perdido: `bash scripts/cleanup.sh -y`, reconstruir `lab-app:1.0` si hace falta (ver arriba) y retomar desde el ejercicio en curso con su `check.sh --pre`.

## Preguntas que suelen salir

- **¿Por qué no uso `sudo podman`?** Porque rootless es el punto: si algo escapa del contenedor, solo tiene tus permisos. Además, `sudo podman` usa otro almacenamiento y no verías tus imágenes.
- **¿Puedo seguir escribiendo `docker`?** Sí: `alias docker=podman`, o el paquete `podman-docker`. Casi todos los comandos son iguales.
- **¿Por qué los nombres de imagen tan largos?** Para no depender de la configuración de *short names* de cada distro ([troubleshooting](troubleshooting.md)).
- **¿`podman compose` o `podman-compose`?** `podman compose` es un envoltorio que llama al proveedor que tengas instalado (`podman-compose` o `docker-compose`).
- **¿Qué pasa con mis contenedores si reinicio la máquina?** Se quedan parados, salvo que los gestione systemd: eso es el ejercicio 11.
- **¿Por qué el contador volvió a 1?** Porque los datos de Redis no estaban en un volumen. Es justo lo que enseña el 09, paso 3.

## Si alguien no tiene Linux

En macOS y Windows, Podman corre dentro de una máquina virtual Linux: `podman machine init && podman machine start`. Casi todo funciona igual, con estas diferencias:

- **05, pasos 6–8 (UIDs):** los números son los de la VM, no los de tu Mac/Windows.
- **Bind mounts:** las carpetas de tu `$HOME` se comparten con la VM; otras rutas pueden no estar.
- **11 y 12 (systemd/Quadlet):** systemd vive dentro de la VM. Hay que hacerlos dentro de `podman machine ssh`, con el repo clonado allí. Si no hay tiempo, mejor en pareja con alguien que tenga Linux.

Esta parte no se ha probado en una sesión real: si alguien la hace, apunta qué falló.

## Después de la sesión

1. Rellena la columna **Real** de la tabla de módulos y añade una entrada en las notas de ediciones.
2. Pasa una encuesta de 3 preguntas: ¿qué módulo te costó más?, ¿qué faltó explicar?, ¿lo recomendarías?
3. Lo que haya que cambiar va a una revisión nueva en `docs/revisiones/` (en la raíz del repo), como la de la v1.

## Notas de ediciones

### v1 · primera edición

Los hallazgos están en la [revisión de la v1](../../../docs/revisiones/podman-v1.md). Tiempos reales y anécdotas: **pendiente de anotar** por quien la impartió.
