# 🔐 Seguridad de contenedores

> Partes de una imagen de `lab-app` hecha **mal a propósito** (base vieja, dependencias con CVE, root, un secreto en una capa) y la endureces módulo a módulo hasta que pasa una puerta de auditoría y entregas el paquete de evidencias que pediría un área de ciberseguridad. Para quien ya construye y corre imágenes con Podman.

> [!NOTE]
> **En construcción.** Hechos: 00, 01 y 02. El plan completo está en el [ROADMAP](../docs/ROADMAP.md) (fase 1).

## Requisitos

- El taller de [Podman](../podman/README.md) (ejercicios 05, 06 y 11), o saber construir y correr imágenes.
- Podman 5 en modo rootless, `python3` y **8 GB libres** (las bases de datos de los escáneres ocupan ~6 GB).
- Nada más: Trivy y Grype corren como contenedores con la versión fija (`docker.io/aquasec/trivy:0.77.0`, `docker.io/anchore/grype:v0.122.1`). No se instala nada ni se usa `sudo`.

## Cómo usarlo

```console
$ cd seguridad-contenedores
$ bash scripts/doctor.sh        # ¿está lista tu máquina?
$ xdg-open docs/index.html      # guía visual
```

Todos los comandos se ejecutan desde esta carpeta. Cada ejercicio tiene un `check.sh` que verifica tu trabajo, y `check.sh --pre` que te dice si puedes empezarlo. Lo que generas va a `trabajo/` (imágenes exportadas) y `evidencias/` (reportes y excepciones); git ignora las dos.

**Las evidencias que se piden** (detalle en [00 · Conceptos](docs/md/00-conceptos.md#qué-pide-un-auditor)): reporte de Trivy **sin CRITICAL ni HIGH con arreglo**, excepciones justificadas (OpenVEX o `.trivyignore.yaml` con motivo), SBOM en CycloneDX y firma con cosign.

## Ruta

| # | Ejercicio | Aprenderás | Tiempo |
|---|---|---|---|
| 00 | [Conceptos](docs/md/00-conceptos.md) | CVE, CVSS, EPSS, KEV, SBOM, VEX, cadena de suministro y qué pide un auditor | 15 min |
| 01 | [Escanear una imagen](exercises/01-escanear/README.md) | Trivy y Grype sin instalar nada; severidades y «tiene arreglo»; tabla, JSON y SARIF; la puerta con `--exit-code`; bases de datos offline | 35 min |
| 02 | [Leer y triar un reporte](exercises/02-triar/README.md) | De 12 000 hallazgos a una lista de decisiones; excepciones con motivo y caducidad en `.trivyignore.yaml` y OpenVEX | 40 min |
| 03 | Elegir la imagen base | `-slim`, `-alpine`, distroless, UBI micro; fijar por *digest* | — |
| 04 | Containerfile seguro | Linter, sin root, multi-stage, secretos en capas | — |
| 05 | SBOM | CycloneDX, generarlo y escanearlo | — |
| 06 | Firmar y verificar | cosign y un registry local; rechazar imágenes sin firma | — |
| 07 | Mínimo privilegio al correr | `--cap-drop`, `--read-only`, `no-new-privileges`, Quadlet | — |
| 08 | Secretos en ejecución | `podman secret` | — |
| 09 | La puerta de auditoría | Un script que junta todo lo anterior | — |
| 10 | Reto final | El paquete de evidencias de una imagen nueva | — |

## Para quien edita el taller

- Las páginas HTML se generan: edita los `.md` y ejecuta `python3 scripts/build-docs.py`.
- **Convenciones de las guías** (las comparten todos los talleres; se ven en `docs/diseno.html`):
  - bloque `console` con `$ comando` y la salida **real** debajo (el probador ejecuta las líneas con `$`). Las fechas de las líneas `INFO` de Trivy se omiten;
  - bloque `anatomia` la primera vez que aparece un comando con tres o más piezas nuevas;
  - avisos con emoji al inicio de la cita: `> 💡` consejo, `> ⚠️` cuidado, `> 🔁` si vienes de otra herramienta, `> 🐚 **Shell · tema:**` explicación de bash.
- La imagen mala está en [`lab-app/`](lab-app/Containerfile); su `.env` es un secreto **sintético**.
- Los `check.sh` no dependen del número de CVE (cambia cada día): revisan formatos, justificaciones y que las excepciones se refieran a hallazgos reales.
- Prueba de punta a punta: `python3 scripts/test-workshop.py --yes` (crea la imagen `localhost/sc-app:mala` y usa el volumen `sc-cache`).
