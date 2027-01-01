#!/usr/bin/env bash
# Revisa que cada excepción esté justificada y se refiera a un hallazgo real; no depende de cuántos CVE haya.
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "02 · Antes de empezar"
  check "python3 está instalado (lo usan los check.sh)" "sudo apt install python3" command -v python3
  check "existe trabajo/sc-app-mala.tar (ejercicio 01)" "haz el ejercicio 01, pasos 1 y 2" file_exists trabajo/sc-app-mala.tar
  check "existe evidencias/trivy-mala.json (ejercicio 01)" "ejercicio 01, paso 8" json_has evidencias/trivy-mala.json Results
  check "el volumen sc-cache existe (bases de datos)" "ejercicio 01, pasos 3 y 9" volume_exists sc-cache
  pre_done
fi

IGN=evidencias/trivyignore.yaml VEX=evidencias/vex.openvex.json

# trivyignore.yaml sin PyYAML: cada «- id:» abre una entrada; dentro debe haber statement y expired_at (fecha futura)
ign_ids() { grep -oP '^\s*-\s*id:\s*\K\S+' "$IGN"; }
ign_ok() {
  python3 - "$IGN" <<'PY'
import datetime, re, sys
entries, cur = [], None
for ln in open(sys.argv[1]):
    m = re.match(r"\s*-\s*id:\s*(\S+)", ln)
    if m:
        cur = {"id": m.group(1)}; entries.append(cur); continue
    m = re.match(r"\s*(statement|expired_at):\s*(.+)", ln)
    if m and cur is not None:
        cur[m.group(1)] = m.group(2).strip().strip('"\'')
ok = bool(entries)
for e in entries:
    if len(e.get("statement", "")) < 15:
        print("sin motivo (statement):", e["id"]); ok = False
    try:
        if datetime.date.fromisoformat(e["expired_at"][:10]) <= datetime.date.today():
            print("caducada:", e["id"]); ok = False
    except (KeyError, ValueError):
        print("sin fecha válida (expired_at):", e["id"]); ok = False
sys.exit(0 if ok else 1)
PY
}

vex_ok() {
  python3 - "$VEX" <<'PY'
import json, sys
J = {"component_not_present", "vulnerable_code_not_present", "vulnerable_code_not_in_execute_path",
     "vulnerable_code_cannot_be_controlled_by_adversary", "inline_mitigations_already_exist"}
d = json.load(open(sys.argv[1]))
st = d.get("statements") or []
ok = d.get("@context", "").startswith("https://openvex.dev/ns") and bool(d.get("author")) and bool(st)
for s in st:
    name = (s.get("vulnerability") or {}).get("name", "?")
    if not s.get("products"):
        print("sin products:", name); ok = False
    if s.get("status") == "not_affected" and s.get("justification") not in J:
        print("not_affected sin justificación válida:", name); ok = False
    if s.get("status") == "affected" and not s.get("action_statement"):
        print("affected sin action_statement:", name); ok = False
    if s.get("status") not in ("not_affected", "affected", "fixed", "under_investigation"):
        print("status inválido:", name); ok = False
sys.exit(0 if ok else 1)
PY
}
vex_ids() { python3 -c 'import json,sys; [print(s["vulnerability"]["name"]) for s in json.load(open(sys.argv[1]))["statements"]]' "$VEX"; }

# Todas las excepciones existen en el reporte original y ninguna sale en el triado
ids_in() { python3 -c 'import json,sys; print("\n".join(v["VulnerabilityID"] for r in json.load(open(sys.argv[1]))["Results"] for v in r.get("Vulnerabilities") or []))' "$1" | sort -u; }
exceptions_applied() {
  local ids orig tri
  ids=$( { ign_ids; vex_ids; } | sort -u); [[ -n $ids ]] || return 1
  orig=$(ids_in evidencias/trivy-mala.json); tri=$(ids_in evidencias/trivy-triado.json)
  [[ -z $(comm -23 <(echo "$ids") <(echo "$orig")) ]] && [[ -z $(comm -12 <(echo "$ids") <(echo "$tri")) ]]
}

title "02 · Leer y triar un reporte"
check "existe evidencias/trivyignore.yaml" "paso 5: créalo con tu editor" file_exists "$IGN"
check "cada excepción del YAML tiene motivo (statement) y caduca en el futuro (expired_at)" \
  "paso 5: a alguna '- id:' le falta statement o expired_at, o su fecha ya pasó" ign_ok
check "evidencias/vex.openvex.json es OpenVEX y cada declaración está justificada" \
  "paso 6: @context, author, products y justification (uno de los 5 valores)" vex_ok
check "existe el reporte triado evidencias/trivy-triado.json" "paso 8: --ignorefile … --vex … --format json -o …" \
  json_has evidencias/trivy-triado.json Results
check "las excepciones son de hallazgos reales y no aparecen en el reporte triado" \
  "¿el id está bien escrito? ¿regeneraste trivy-triado.json después de editar las excepciones?" exceptions_applied
summary
