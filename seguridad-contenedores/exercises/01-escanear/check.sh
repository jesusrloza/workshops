#!/usr/bin/env bash
# No depende de cuántos CVE salgan (cambian cada día): revisa que cada reporte exista y tenga el formato pedido.
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "01 · Antes de empezar"
  check "podman está instalado" "sudo apt install podman" command -v podman
  check "python3 está instalado (lo usan los check.sh)" "sudo apt install python3" command -v python3
  check "al menos 8 GB libres (las bases de datos ocupan ~6 GB)" "libera espacio: podman system df te dice qué ocupa" free_gb 8
  check "no queda una imagen exportada de otro intento" "podman save no sobrescribe: rm trabajo/sc-app-mala.tar" \
    test ! -e trabajo/sc-app-mala.tar
  pre_done
fi

sarif_ok() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if d.get("version")=="2.1.0" and d["runs"][0]["tool"]["driver"]["name"]=="Trivy" else 1)' "$1"; }
trivy_ok() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if d.get("ArtifactType")=="container_image" and d.get("Results") else 1)' "$1"; }

title "01 · Escanear una imagen"
check "existe la imagen localhost/sc-app:mala" "paso 1: podman build -t localhost/sc-app:mala lab-app" image_exists localhost/sc-app:mala
check "la imagen está exportada en trabajo/sc-app-mala.tar" "paso 2: podman save" file_exists trabajo/sc-app-mala.tar
check "el volumen sc-cache existe (bases de datos)" "pasos 3 y 9: descarga las bases de datos" volume_exists sc-cache
check "evidencias/trivy-mala.json es un reporte JSON de Trivy de una imagen" "paso 8: --format json -o evidencias/trivy-mala.json" \
  trivy_ok evidencias/trivy-mala.json
check "evidencias/trivy-mala.sarif es SARIF 2.1.0 de Trivy" "paso 8: --format sarif -o evidencias/trivy-mala.sarif" \
  sarif_ok evidencias/trivy-mala.sarif
check "evidencias/grype-mala.json es un reporte JSON de Grype" "paso 9: -o json=evidencias/grype-mala.json" \
  json_has evidencias/grype-mala.json matches
summary
