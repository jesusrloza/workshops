# 🔀 n8n: automatización de procesos

> Taller práctico de n8n, de lo básico a lo avanzado. Empieza con qué es un flujo, un *item* y una expresión, y termina con lo necesario para ofrecer el servicio: diagnosticar procesos de una empresa o una dependencia de gobierno, automatizarlos, desplegar n8n en un VPS y operarlo.

**Estado:** en construcción: hechos del 00 al 10. El temario y las decisiones abiertas están en [docs/ROADMAP.md](../docs/ROADMAP.md#fase-8---n8n-automatización-de-procesos).

## Requisitos

- Podman 5 (rootless) y haber hecho Podman 01–10, o saber usar volúmenes, redes y Compose.
- Unos 2 GB libres para las imágenes. Después de la primera descarga, todo funciona offline.

## Cómo usarlo

```console
$ cd n8n
$ bash scripts/doctor.sh        # ¿está lista tu máquina?
$ xdg-open docs/index.html      # guía visual
```

Cada ejercicio tiene un `check.sh` que verifica tu trabajo, y `check.sh --pre` que te dice si puedes empezarlo. Todo lo que crea el taller lleva el prefijo `n8n-lab-`.

## Ruta

| # | Ejercicio | Aprenderás |
|---|---|---|
| 00 | [Conceptos](docs/md/00-conceptos.md) | Procesos, workflows, nodos e *items*; n8n frente a otras herramientas; la licencia |
| 01 | [El laboratorio](exercises/01-laboratorio/README.md) | n8n en Podman con volumen, propietario, importar, ejecutar y exportar workflows |
| 02 | [Datos e *items*](exercises/02-datos-items/README.md) | *Items*, expresiones, Split Out, IF, Merge y Summarize |
| 03 | [Webhooks y HTTP](exercises/03-webhooks-http/README.md) | La API de la dependencia, webhooks, HTTP Request, publicar y validar la entrada |
| 04 | [Horarios, paginación y lotes](exercises/04-horarios-lotes/README.md) | Schedule, paginación, Loop Over Items, Wait, límites de una API e idempotencia |
| 05 | [El nodo Code](exercises/05-nodo-code/README.md) | JavaScript en un workflow: vencimientos en días hábiles; *Execute Once*; cuándo no usar Code |
| 06 | [Credenciales y correo](exercises/06-credenciales-correo/README.md) | Credenciales cifradas, Mailpit, Merge por campos y un aviso por correo a cada área |
| 07 | [Bases de datos](exercises/07-bases-de-datos/README.md) | Postgres con un usuario de permisos mínimos, *upsert* idempotente e inyección SQL frente a parámetros |
| 08 | [Archivos](exercises/08-archivos/README.md) | Subir un CSV a un webhook, quitar duplicados, acuse en CSV, reporte en Excel y texto de un PDF |
| 09 | [Errores y robustez](exercises/09-errores/README.md) | Error workflow por correo, estado a medias, reintentos, salida de error por fila e `Idempotency-Key` |
| 10 | [IA local](exercises/10-ia/README.md) | Ollama en un contenedor, Text Classifier e Information Extractor, temperatura, lote de prueba, alucinaciones e inyección de instrucciones |

## La licencia de n8n

n8n es *fair-code* (Sustainable Use License), no software libre. Para aprender y para usarlo dentro de una organización no hay problema; para venderlo como servicio hay límites. El módulo 00 los explica.

## Para quien edita el taller

- Las páginas HTML se generan: edita los `.md` y ejecuta `python3 scripts/build-docs.py`.
- Lo que el alumno hace en el editor se importa con `bash scripts/importa-solucion.sh NN` (el probador lo usa vía `[test]` del `workshop.toml`).
- Prueba de punta a punta: `python3 scripts/test-workshop.py --dry-run` (y sin `--dry-run`, en una VM).
