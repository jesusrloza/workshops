#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
R="python3 scripts/revisar.py"
if pre_mode; then
  title "01 · Antes de empezar"
  check "claude está instalado" "instala Claude Code u otro agente (ver README del taller)" command -v claude
  check "python3 está instalado (para scripts/revisar.py)" "sudo apt install python3" command -v python3
  pre_done
fi

title "01 · Explorar opciones"
check "el repo de práctica está en $LAB, con la rama podio" "paso 1: git clone material/luciernagas.bundle" \
  bash -c "git -C $LAB rev-parse -q --verify podio >/dev/null"
check "los enfoques pasan la revisión (un archivo, sin red, comparables, citas reales)" \
  "paso 3: $R enfoques $LAB/salida/enfoques.html --repo $LAB" \
  bash -c "$R enfoques $LAB/salida/enfoques.html --repo $LAB >/dev/null"
check "el plan pasa la revisión (hitos verificables, riesgos, citas reales)" \
  "paso 5: $R plan $LAB/salida/plan.html --repo $LAB" \
  bash -c "$R plan $LAB/salida/plan.html --repo $LAB >/dev/null"
check "el plan parte del enfoque recomendado" "paso 5: el prompt del plan empieza leyendo salida/enfoques.html" \
  bash -c "e=\$(grep -o 'data-enfoque=\"[^\"]*\"[^>]*data-recomendado' $LAB/salida/enfoques.html | head -1 | cut -d'\"' -f2); [ -n \"\$e\" ] && grep -qi \"\$e\" $LAB/salida/plan.html"
summary
