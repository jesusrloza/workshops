#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
DIR=$(dirname "$0")
if pre_mode; then
  title "08 · Antes de empezar"
  check "n8n-lab está corriendo" "podman start n8n-lab-api n8n-lab (o haz el 03)" container_running n8n-lab
  check "n8n-lab-api está corriendo" "podman start n8n-lab-api" container_running n8n-lab-api
  check "n8n-lab-db está corriendo" "podman start n8n-lab-db (o haz el 07)" container_running n8n-lab-db
  check "la tabla solicitudes existe" "haz el 07 (pasos 1 y 2)" test "$(db_sql "SELECT to_regclass('solicitudes')")" = solicitudes
  pre_done
fi

ACUSE=$(mktemp); XLSX=$(mktemp); trap 'rm -f "$RUN" "$ACUSE" "$XLSX"' EXIT
acuse_ok()   { curl -fs -F "archivo=@$DIR/captura-ventanilla.csv" localhost:5678/webhook/captura > "$ACUSE" && head -1 "$ACUSE" | grep -q folio; }
cuatro()     { [[ $(grep -c '^OP-' "$ACUSE") == 4 ]]; }
normaliza()  { ! grep -q 'tomás aguilar' "$ACUSE"; }
registro()   { [[ $(api_total) == 16 ]]; }
filas_xlsx() {   # filas de la primera hoja (con el encabezado)
  python3 -c "import zipfile, re, sys; print(len(re.findall('<row ', zipfile.ZipFile(sys.argv[1]).read('xl/worksheets/sheet1.xml').decode())))" "$XLSX" 2>/dev/null
}
xlsx_ok()    { curl -fs -o "$XLSX" localhost:5678/webhook/reporte && [[ $(filas_xlsx) == $(( $(db_sql 'SELECT count(*) FROM solicitudes') + 1 )) ]]; }
folio_pdf()  { [[ $(curl -fs -F "archivo=@$DIR/oficio-mirador.pdf" localhost:5678/webhook/oficio | jq -r .folio) == OP-2026-0005 ]]; }

title "08 · Archivos"
for w in 'Captura de ventanilla' 'Reporte en Excel' 'Leer oficio'; do
  check "existe el workflow «$w»" "pasos 2–6" test -n "$(workflow_id "$w")"
done
api_reset   # la API vuelve a sus 12 solicitudes
check "POST /webhook/captura devuelve un acuse en CSV" "pasos 2 y 4: publícalo; Respond With Binary File" acuse_ok
check "el acuse trae 4 folios (6 filas, 2 repetidas)" "paso 3: Remove Duplicates por nombre, colonia y tipo" cuatro
check "la fila «tomás aguilar » cuenta como repetida" "paso 3: normaliza antes de quitar duplicados" normaliza
check "la API pasó de 12 a 16 solicitudes" "paso 4: un POST por fila sin repetir" registro
check "GET /webhook/reporte devuelve un Excel con una fila por solicitud" "paso 5: Select con Return All y Convert to File → XLSX" xlsx_ok
check "POST /webhook/oficio encuentra el folio OP-2026-0005 en el PDF" "paso 6: Extract From PDF y la expresión regular" folio_pdf
api_reset
summary
