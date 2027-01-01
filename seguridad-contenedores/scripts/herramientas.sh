#!/usr/bin/env bash
# Trivy y Grype como contenedores: no se instala nada en tu máquina.
# Uso (desde la carpeta del taller):  source scripts/herramientas.sh
#
# - Versiones fijas: un escáner nuevo puede cambiar las salidas de las guías.
# - --network none: escanean sin red, con la base de datos del volumen sc-cache
#   (se descarga aparte; ver el ejercicio 01, «Paso 3» y «Paso 9»).
# - "$PWD":/work: ven la carpeta actual (la imagen exportada y evidencias/). :z es para SELinux.
SC_TRIVY=docker.io/aquasec/trivy:0.77.0
SC_GRYPE=docker.io/anchore/grype:v0.122.1

trivy() {
  podman run --rm --network none -v sc-cache:/root/.cache -v "$PWD":/work:z -w /work "$SC_TRIVY" "$@"
}

# GRYPE_DB_VALIDATE_AGE=false: sin esto, Grype se niega a usar una base de más de 5 días (taller sin red).
grype() {
  podman run --rm --network none -v sc-cache:/.cache -v "$PWD":/work:z -w /work \
    -e GRYPE_DB_AUTO_UPDATE=false -e GRYPE_CHECK_FOR_APP_UPDATE=false -e GRYPE_DB_VALIDATE_AGE=false \
    "$SC_GRYPE" "$@"
}
