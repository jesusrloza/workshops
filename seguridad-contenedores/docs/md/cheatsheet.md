# Cheat sheet

> Los comandos del taller en una página. Todo desde la carpeta del taller, después de `source scripts/herramientas.sh`.

## Preparar

| Comando | Para qué |
|---|---|
| `podman save -o trabajo/IMG.tar IMAGEN` | Exportar una imagen para escanearla (no sobrescribe: borra antes el `.tar`) |
| `podman run --rm -v sc-cache:/root/.cache docker.io/aquasec/trivy:0.77.0 image --download-db-only --no-progress` | Descargar o actualizar la base de Trivy (con red) |
| `podman run --rm -v sc-cache:/.cache docker.io/anchore/grype:v0.122.1 db update` | Descargar o actualizar la base de Grype (con red) |
| `podman system df -v \| grep sc-cache` | Cuánto ocupan las bases |

## Trivy

| Comando | Para qué |
|---|---|
| `trivy image --skip-db-update -q --input trabajo/IMG.tar` | Escanear, sin red |
| `… --severity CRITICAL,HIGH --ignore-unfixed` | Solo lo grave y con arreglo |
| `… --exit-code 1` | Salir con 1 si queda algo (la puerta) |
| `… --pkg-types os` · `--pkg-types library` | Solo sistema operativo · solo paquetes del lenguaje |
| `… --table-mode detailed` | Tabla sin el resumen de arriba |
| `… --format json -o evidencias/X.json` · `--format sarif` | Reportes para guardar |
| `… --ignorefile evidencias/trivyignore.yaml` | Aplicar excepciones de Trivy |
| `… --vex evidencias/vex.openvex.json` | Aplicar declaraciones OpenVEX |
| `… --show-suppressed` | Listar lo suprimido y por qué |
| `trivy convert --format template --template '…' evidencias/X.json` | Releer un reporte guardado, sin escanear |

## Grype

| Comando | Para qué |
|---|---|
| `grype docker-archive:trabajo/IMG.tar -q` | Escanear, sin red |
| `… -o table=A.txt -o json=A.json` | Varios reportes de un solo escaneo |
| `… --only-fixed` | Solo lo que tiene arreglo |
| `… --by-cve --vex evidencias/vex.openvex.json --show-suppressed` | Aplicar OpenVEX (con ids CVE) |
