#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
MODELO=qwen2.5:3b
MINIMO=9   # de 12: el modelo puede variar de un equipo a otro, así que no se exige el 100 %
if pre_mode; then
  title "10 · Antes de empezar"
  check "n8n-lab está corriendo" "podman start n8n-lab" container_running n8n-lab
  check "n8n-lab está en la red n8n-lab-red" "el 03, paso 1" on_network n8n-lab n8n-lab-red
  pre_name n8n-lab-ia
  pre_port 11434
  pre_done
fi

modelo_listo() { podman exec n8n-lab-ia ollama list | grep -q "^$MODELO "; }
# Un acierto: el correo salió solo por la rama de su área (ramas en el orden de las categorías; la 6.ª es «Other»)
aciertos() {
  jq '[.data.resultData.runData["Clasificar por área"][0].data.main | to_entries[] | .key as $k
       | .value[]?.json | {id, esperada, rama: (["OBR","AGU","ALU","TES","DUR","OTRO"][$k])}]
      | group_by(.id) | map(select(length == 1 and .[0].rama == .[0].esperada)) | length' "$RUN"
}
al_menos() { (( $1 >= $2 )); }

title "10 · IA local en un workflow"
cid=$(workflow_id 'Clasificar correos')
check "existe el workflow «Clasificar correos»" "pasos 4 a 6" test -n "$cid"
check "hay una credencial de Ollama" "paso 3: Base URL http://n8n-lab-ia:11434" cred_tipo ollamaApi
check "«Clasificar por área» es un Text Classifier con las 5 áreas y la rama «Other»" "paso 4" \
  workflow_jq "$cid" 'any(.nodes[]; .name == "Clasificar por área" and .type == "@n8n/n8n-nodes-langchain.textClassifier"
    and ([.parameters.categories.categories[].category] | sort) == ["AGU","ALU","DUR","OBR","TES"] and .parameters.options.fallback == "other")'
check "todos los modelos son $MODELO con temperatura 0" "pasos 4 y 6: Options → Sampling Temperature" \
  workflow_jq "$cid" '[.nodes[] | select(.type == "@n8n/n8n-nodes-langchain.lmChatOllama")] | length > 0 and all(.parameters.model == "'$MODELO'" and .parameters.options.temperature == 0)'
check "«Extraer datos» es un Information Extractor con salida de error" "paso 6: Settings → On Error → Continue (using error output)" \
  workflow_jq "$cid" 'any(.nodes[]; .name == "Extraer datos" and .type == "@n8n/n8n-nodes-langchain.informationExtractor" and .onError == "continueErrorOutput")'

if ! container_running n8n-lab-ia; then
  printf '  %s– n8n-lab-ia no está corriendo: se omiten las pruebas con el modelo (pasos 1 y 2)%s\n' "$C_DIM" "$C_0"
  summary; exit
fi
check "n8n-lab-ia está en la red n8n-lab-red" "paso 1: --network n8n-lab-red" on_network n8n-lab-ia n8n-lab-red
check "el modelo $MODELO está descargado" "paso 2: podman exec n8n-lab-ia ollama pull $MODELO" modelo_listo
printf '  %s… ejecutando el lote de 12 correos (en CPU tarda un minuto y medio)%s\n' "$C_DIM" "$C_0"
check "el workflow termina sin errores" "ábrelo en el editor y mira qué nodo queda en rojo" workflow_run "$cid"
n=$(aciertos 2>/dev/null || echo 0)
check "el modelo acierta al menos $MINIMO de 12 (acertó $n)" "pasos 4 y 5: categorías, descripciones y System Prompt" al_menos "$n" "$MINIMO"
check "el correo de spam (11) va a «Other»" "paso 4: When No Clear Match → Output on Extra, 'Other' Branch" \
  node_jq "Clasificar por área" 'any(.[]; .id == 11)' 5
check "«Ficha» tiene la ubicación y el resumen de al menos 8 correos" "paso 6" \
  jq -e '[.data.resultData.runData.Ficha[]?.data.main[0][]?.json | select(.resumen != "")] | length >= 8' "$RUN"
summary
